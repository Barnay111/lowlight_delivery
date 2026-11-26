package kz.fangapp.backend.iiko.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import java.math.BigDecimal;
import java.util.List;

public final class IikoDictionaryDtos {
    private IikoDictionaryDtos() {}

    // --- Organizations ---
    public record OrganizationsRequest(
        List<String> organizationIds,
        Boolean returnAdditionalInfo,
        Boolean includeDisabled
    ) {
        public static OrganizationsRequest all() {
            return new OrganizationsRequest(null, false, false);
        }
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record OrganizationsResponse(
        String correlationId,
        List<OrganizationItem> organizations
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record OrganizationItem(
        String id,
        String name,
        String country,
        String restaurantAddress,
        BigDecimal latitude,
        BigDecimal longitude,
        Boolean useUserving
    ) {}

    // --- Terminal Groups ---
    public record TerminalGroupsRequest(
        List<String> organizationIds,
        Boolean includeDisabled
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record TerminalGroupsResponse(
        String correlationId,
        List<TerminalGroupOrgItem> terminalGroups
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record TerminalGroupOrgItem(
        String organizationId,
        List<TerminalGroupItem> items
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record TerminalGroupItem(
        String id,
        String organizationId,
        String name,
        String address,
        String timeZone
    ) {}

    // --- Order Types ---
    public record OrderTypesRequest(
        List<String> organizationIds
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record OrderTypesResponse(
        String correlationId,
        List<OrderTypeOrgItem> orderTypes
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record OrderTypeOrgItem(
        String organizationId,
        List<OrderTypeItem> items
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record OrderTypeItem(
        String id,
        String name,
        String orderServiceType // e.g. "DeliveryByCourier", "DeliveryByPickUp"
    ) {}

    // --- Payment Types ---
    public record PaymentTypesRequest(
        List<String> organizationIds
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record PaymentTypesResponse(
        String correlationId,
        List<PaymentTypeItem> paymentTypes
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record PaymentTypeItem(
        String id,
        String code,
        String name,
        String comment,
        Boolean combinable,
        Boolean isApplicableForDelivery,
        Boolean isApplicableForPayment,
        String paymentTypeKind // e.g. "Cash", "Card"
    ) {}
}
