package service

import (
	"context"
	"log/slog"
	"regexp"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"lowlight/backend/internal/apperr"
	"lowlight/backend/internal/integrations/iiko"
	"lowlight/backend/internal/store"
)

// --- Settings & dictionaries ----------------------------------------------------------------

type IikoSettings struct {
	Enabled             bool    `json:"enabled"`
	APILogin            *string `json:"apiLogin"`
	OrganizationID      *string `json:"organizationId"`
	TerminalGroupID     *string `json:"terminalGroupId"`
	DeliveryOrderTypeID *string `json:"deliveryOrderTypeId"`
	PickupOrderTypeID   *string `json:"pickupOrderTypeId"`
	CashPaymentTypeID   *string `json:"cashPaymentTypeId"`
	CardPaymentTypeID   *string `json:"cardPaymentTypeId"`
}

func (s *Service) IikoSettings(ctx context.Context, ownerID uuid.UUID) (*IikoSettings, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	return &IikoSettings{Enabled: r.IikoEnabled, APILogin: r.IikoAPILogin, OrganizationID: r.IikoOrganizationID,
		TerminalGroupID: r.IikoTerminalGroupID, DeliveryOrderTypeID: r.IikoDeliveryOrderTypeID,
		PickupOrderTypeID: r.IikoPickupOrderTypeID, CashPaymentTypeID: r.IikoCashPaymentTypeID,
		CardPaymentTypeID: r.IikoCardPaymentTypeID}, nil
}

func (s *Service) UpdateIikoSettings(ctx context.Context, ownerID uuid.UUID, in IikoSettings) (*IikoSettings, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	r.IikoEnabled, r.IikoAPILogin, r.IikoOrganizationID = in.Enabled, in.APILogin, in.OrganizationID
	r.IikoTerminalGroupID, r.IikoDeliveryOrderTypeID = in.TerminalGroupID, in.DeliveryOrderTypeID
	r.IikoPickupOrderTypeID, r.IikoCashPaymentTypeID, r.IikoCardPaymentTypeID = in.PickupOrderTypeID, in.CashPaymentTypeID, in.CardPaymentTypeID
	if err := store.UpdateRestaurantIiko(ctx, s.pool, r); err != nil {
		return nil, err
	}
	return &in, nil
}

type IikoTestConnectionResponse struct {
	Success       bool                `json:"success"`
	Message       string              `json:"message"`
	Organizations []iiko.Organization `json:"organizations"`
}

func (s *Service) IikoTestConnection(ctx context.Context, ownerID uuid.UUID, apiLogin *string) (*IikoTestConnectionResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	login := r.IikoAPILogin
	if apiLogin != nil && strings.TrimSpace(*apiLogin) != "" {
		login = apiLogin
	}
	orgs, err := s.iiko.Organizations(ctx, login)
	if err != nil {
		return &IikoTestConnectionResponse{Success: false, Message: "Connection error: " + err.Error(),
			Organizations: []iiko.Organization{}}, nil
	}
	return &IikoTestConnectionResponse{Success: true, Message: "Successfully connected to iikoCloud", Organizations: orgs}, nil
}

// iikoOrg resolves the organization for a dictionary call; nil means "none configured".
func (s *Service) iikoOrg(ctx context.Context, ownerID uuid.UUID, orgID *string) (*store.Restaurant, []string, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, nil, err
	}
	id := r.IikoOrganizationID
	if orgID != nil {
		id = orgID
	}
	if id == nil || strings.TrimSpace(*id) == "" {
		return r, nil, nil
	}
	return r, []string{*id}, nil
}

func (s *Service) IikoTerminalGroups(ctx context.Context, ownerID uuid.UUID, orgID *string) (any, error) {
	r, orgs, err := s.iikoOrg(ctx, ownerID, orgID)
	if err != nil || orgs == nil {
		return []any{}, err
	}
	return s.iiko.TerminalGroups(ctx, r.IikoAPILogin, orgs)
}

func (s *Service) IikoOrderTypes(ctx context.Context, ownerID uuid.UUID, orgID *string) (any, error) {
	r, orgs, err := s.iikoOrg(ctx, ownerID, orgID)
	if err != nil || orgs == nil {
		return []any{}, err
	}
	return s.iiko.OrderTypes(ctx, r.IikoAPILogin, orgs)
}

func (s *Service) IikoPaymentTypes(ctx context.Context, ownerID uuid.UUID, orgID *string) (any, error) {
	r, orgs, err := s.iikoOrg(ctx, ownerID, orgID)
	if err != nil || orgs == nil {
		return []any{}, err
	}
	return s.iiko.PaymentTypes(ctx, r.IikoAPILogin, orgs)
}

// --- Menu sync ------------------------------------------------------------------------------

type MenuSyncResult struct {
	CategoriesCreated int `json:"categoriesCreated"`
	ItemsImported     int `json:"itemsImported"`
	ItemsUpdated      int `json:"itemsUpdated"`
}

// SyncIikoMenu imports or updates dishes and categories from iiko into the venue's menu.
func (s *Service) SyncIikoMenu(ctx context.Context, ownerID uuid.UUID) (*MenuSyncResult, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	if r.IikoOrganizationID == nil || strings.TrimSpace(*r.IikoOrganizationID) == "" {
		return nil, apperr.BadRequest("Restaurant does not have an iiko organizationId configured")
	}
	nom, err := s.iiko.Nomenclature(ctx, r.IikoAPILogin, *r.IikoOrganizationID)
	if err != nil {
		return nil, err
	}
	result := &MenuSyncResult{}
	if nom == nil || nom.Products == nil {
		return result, nil
	}
	key := func(s string) string { return strings.ToLower(strings.TrimSpace(s)) }
	err = s.inTx(ctx, func(tx pgx.Tx) error {
		categories, err := store.ListAllCategories(ctx, tx, r.ID)
		if err != nil {
			return err
		}
		byName := map[string]*store.Category{}
		for _, c := range categories {
			if c.NameRu != nil {
				if _, dup := byName[key(*c.NameRu)]; !dup {
					byName[key(*c.NameRu)] = c
				}
			}
		}
		groups := map[string]string{}
		for _, g := range nom.Groups {
			if _, dup := groups[g.ID]; !dup {
				groups[g.ID] = g.Name
			}
		}
		items, err := store.ListMenuItemsByCafe(ctx, tx, r.ID)
		if err != nil {
			return err
		}
		byIikoID, byItemName := map[string]*store.MenuItem{}, map[string]*store.MenuItem{}
		for _, m := range items {
			if m.IikoItemID != nil && *m.IikoItemID != "" {
				if _, dup := byIikoID[*m.IikoItemID]; !dup {
					byIikoID[*m.IikoItemID] = m
				}
			}
			if m.NameRu != nil && strings.TrimSpace(*m.NameRu) != "" {
				if _, dup := byItemName[key(*m.NameRu)]; !dup {
					byItemName[key(*m.NameRu)] = m
				}
			}
		}

		for _, p := range nom.Products {
			if p.IsDeleted || strings.EqualFold(p.Type, "modifier") {
				continue
			}
			var categoryID *uuid.UUID
			if groupName, ok := groups[p.ParentGroup]; ok && strings.TrimSpace(p.ParentGroup) != "" {
				c := byName[key(groupName)]
				if c == nil {
					name := groupName
					order := int32(len(byName))
					c = &store.Category{CafeID: &r.ID, NameRu: &name, NameKk: &name, NameEn: &name, SortOrder: &order, Active: true}
					if err := store.InsertCategory(ctx, tx, c); err != nil {
						return err
					}
					byName[key(groupName)] = c
					result.CategoriesCreated++
				}
				categoryID = &c.ID
			}
			item := byIikoID[p.ID]
			if item == nil && strings.TrimSpace(p.Name) != "" {
				item = byItemName[key(p.Name)]
			}
			price := decimal.Zero
			if p.Price != nil {
				price = *p.Price
			}
			productID := p.ID
			if item != nil {
				item.IikoItemID, item.Price = &productID, price
				if categoryID != nil && item.CategoryID == nil {
					item.CategoryID = categoryID
				}
				if err := store.UpdateMenuItem(ctx, tx, item); err != nil {
					return err
				}
				result.ItemsUpdated++
				continue
			}
			name := p.Name
			var imageURL *string
			if len(p.ImageLinks) > 0 {
				imageURL = &p.ImageLinks[0]
			}
			newItem := &store.MenuItem{CafeID: r.ID, CategoryID: categoryID, IikoItemID: &productID,
				NameRu: &name, NameKk: &name, NameEn: &name, DescriptionRu: p.Description, DescriptionKk: p.Description,
				DescriptionEn: p.Description, Price: price, ImageURL: imageURL, Available: true}
			if err := store.InsertMenuItem(ctx, tx, newItem); err != nil {
				return err
			}
			result.ItemsImported++
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	slog.Info("Finished iiko menu sync", "cafeId", r.ID, "categoriesCreated", result.CategoriesCreated,
		"itemsImported", result.ItemsImported, "itemsUpdated", result.ItemsUpdated)
	return result, nil
}

// --- Order sync -----------------------------------------------------------------------------

type IikoOrderSyncStatus struct {
	OrderID       string  `json:"orderId"`
	IikoOrderID   *string `json:"iikoOrderId"`
	CorrelationID *string `json:"correlationId"`
	Status        string  `json:"status"`
	ErrorMessage  *string `json:"errorMessage"`
}

func toSyncStatus(o *store.Order) *IikoOrderSyncStatus {
	return &IikoOrderSyncStatus{OrderID: o.ID.String(), IikoOrderID: o.IikoOrderID, CorrelationID: o.IikoCorrelationID,
		Status: o.IikoStatus, ErrorMessage: o.IikoErrorMessage}
}

// RetryIikoOrder re-sends one of the venue's orders to iiko.
func (s *Service) RetryIikoOrder(ctx context.Context, ownerID, orderID uuid.UUID) (*IikoOrderSyncStatus, error) {
	if err := s.checkVenueOrder(ctx, ownerID, orderID); err != nil {
		return nil, err
	}
	o, err := s.SyncOrderToIiko(ctx, orderID)
	if err != nil {
		return nil, err
	}
	return toSyncStatus(o), nil
}

// IikoOrderStatus polls iiko for the creation command's state.
func (s *Service) IikoOrderStatus(ctx context.Context, ownerID, orderID uuid.UUID) (*IikoOrderSyncStatus, error) {
	if err := s.checkVenueOrder(ctx, ownerID, orderID); err != nil {
		return nil, err
	}
	o, err := store.GetOrder(ctx, s.pool, orderID)
	if err != nil {
		return nil, orNotFound(err, "Order not found: %s", orderID)
	}
	if o.IikoCorrelationID == nil || *o.IikoCorrelationID == "" {
		return toSyncStatus(o), nil
	}
	r, err := store.GetRestaurant(ctx, s.pool, o.CafeID)
	if err != nil {
		return nil, orNotFound(err, "Restaurant not found: %s", o.CafeID)
	}
	org := ""
	if r.IikoOrganizationID != nil {
		org = *r.IikoOrganizationID
	}
	status, err := s.iiko.CommandStatus(ctx, r.IikoAPILogin, org, *o.IikoCorrelationID)
	if err != nil {
		slog.Warn("Failed to check iiko command status", "orderId", orderID, "err", err)
		return toSyncStatus(o), nil
	}
	if status.State != nil {
		o.IikoStatus = *status.State
		if status.ErrorDescription != nil {
			o.IikoErrorMessage = status.ErrorDescription
		}
		if err := store.UpdateOrder(ctx, s.pool, o); err != nil {
			return nil, err
		}
	}
	return toSyncStatus(o), nil
}

func (s *Service) checkVenueOrder(ctx context.Context, ownerID, orderID uuid.UUID) error {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return err
	}
	o, err := store.GetOrder(ctx, s.pool, orderID)
	if err != nil {
		return orNotFound(err, "Order not found: %s", orderID)
	}
	if o.CafeID != r.ID {
		return apperr.Forbidden("This order does not belong to your restaurant")
	}
	return nil
}

// SyncOrderToIiko pushes an order to the venue's iiko; failures are recorded on the order,
// never returned to the customer flow.
func (s *Service) SyncOrderToIiko(ctx context.Context, orderID uuid.UUID) (*store.Order, error) {
	o, err := store.GetOrder(ctx, s.pool, orderID)
	if err != nil {
		return nil, orNotFound(err, "Order not found: %s", orderID)
	}
	r, err := store.GetRestaurant(ctx, s.pool, o.CafeID)
	if err != nil {
		return nil, orNotFound(err, "Restaurant not found: %s", o.CafeID)
	}
	switch {
	case !r.IikoEnabled:
		o.IikoStatus = "DISABLED"
	case blank(r.IikoOrganizationID) || blank(r.IikoTerminalGroupID):
		msg := "Missing required iiko settings (organizationId or terminalGroupId)"
		slog.Warn("Cannot sync order to iiko", "orderId", orderID, "reason", msg)
		o.IikoStatus, o.IikoErrorMessage = "CONFIG_ERROR", &msg
	default:
		menuIDs := []uuid.UUID{}
		for _, it := range o.Items {
			if it.MenuItemID != nil {
				menuIDs = append(menuIDs, *it.MenuItemID)
			}
		}
		menu, err := store.MenuItemsByID(ctx, s.pool, menuIDs)
		if err != nil {
			return nil, err
		}
		slog.Info("Sending order to iikoCloud", "orderId", o.ID, "org", *r.IikoOrganizationID, "terminal", *r.IikoTerminalGroupID)
		resp, err := s.iiko.CreateDelivery(ctx, r.IikoAPILogin, buildIikoRequest(r, o, menu))
		if err != nil {
			slog.Error("Failed to push order to iiko", "orderId", o.ID, "err", err)
			msg := err.Error()
			o.IikoStatus, o.IikoErrorMessage = "ERROR", &msg
		} else {
			o.IikoCorrelationID = resp.CorrelationID
			o.IikoStatus = "SENT"
			if resp.OrderInfo != nil {
				o.IikoOrderID = resp.OrderInfo.ID
				if resp.OrderInfo.CreationStatus != nil {
					o.IikoStatus = *resp.OrderInfo.CreationStatus
				}
			}
			o.IikoErrorMessage = nil
		}
	}
	if err := store.UpdateOrder(ctx, s.pool, o); err != nil {
		return nil, err
	}
	return o, nil
}

func blank(s *string) bool { return s == nil || strings.TrimSpace(*s) == "" }

var phoneJunk = regexp.MustCompile(`[^0-9+]`)

func formatIikoPhone(phone string) string {
	if strings.TrimSpace(phone) == "" {
		return "+77000000000"
	}
	cleaned := phoneJunk.ReplaceAllString(phone, "")
	if !strings.HasPrefix(cleaned, "+") {
		if strings.HasPrefix(cleaned, "8") {
			cleaned = "+7" + cleaned[1:]
		} else {
			cleaned = "+" + cleaned
		}
	}
	return cleaned
}

func buildIikoRequest(r *store.Restaurant, o *store.Order, menu map[uuid.UUID]*store.MenuItem) *iiko.CreateDeliveryRequest {
	items := make([]iiko.OrderItemPayload, 0, len(o.Items))
	for _, it := range o.Items {
		productID := it.ID.String()
		if it.MenuItemID != nil {
			if m := menu[*it.MenuItemID]; m != nil {
				productID = m.ID.String()
				if m.IikoItemID != nil && *m.IikoItemID != "" {
					productID = *m.IikoItemID
				}
			}
		}
		items = append(items, iiko.OrderItemPayload{ProductID: productID, Price: it.PriceSnapshot, Type: "Product",
			Amount: decimal.NewFromInt(int64(it.Quantity)), Comment: it.NameSnapshot})
	}
	orderTypeID := r.IikoDeliveryOrderTypeID
	if strings.EqualFold(o.OrderType, "pickup") {
		orderTypeID = r.IikoPickupOrderTypeID
	}
	var point *iiko.DeliveryPoint
	if strings.EqualFold(o.OrderType, "delivery") {
		point = &iiko.DeliveryPoint{Comment: o.Notes}
		point.Address.Street.Name = "Адрес клиента"
		if o.DeliveryAddress != nil {
			point.Address.Street.Name = *o.DeliveryAddress
		}
	}
	var payments []iiko.PaymentPayload
	isCash := strings.EqualFold(o.PaymentMethod, "cash")
	paymentTypeID := r.IikoCardPaymentTypeID
	kind := "Card"
	if isCash {
		paymentTypeID, kind = r.IikoCashPaymentTypeID, "Cash"
	}
	if !blank(paymentTypeID) {
		payments = append(payments, iiko.PaymentPayload{PaymentTypeKind: kind, Sum: o.TotalAmount,
			PaymentTypeID: *paymentTypeID, IsProcessedExternally: !isCash})
	}
	req := &iiko.CreateDeliveryRequest{
		OrganizationID:  *r.IikoOrganizationID,
		TerminalGroupID: *r.IikoTerminalGroupID,
		Order: iiko.OrderPayload{
			ID:             o.ID.String(),
			ExternalNumber: "FANG-" + strings.ToUpper(o.ID.String()[:8]),
			Phone:          formatIikoPhone(o.CustomerPhone),
			Customer:       &iiko.CustomerPayload{Name: o.CustomerName},
			OrderTypeID:    orderTypeID,
			DeliveryPoint:  point,
			Comment:        o.Notes,
			Items:          items,
			Payments:       payments,
		},
	}
	req.CreateOrderSettings = &struct {
		TransportToFrontTimeout int `json:"transportToFrontTimeout"`
	}{TransportToFrontTimeout: 8}
	return req
}
