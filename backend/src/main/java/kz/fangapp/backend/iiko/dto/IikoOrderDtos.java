package kz.fangapp.backend.iiko.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonInclude;
import java.math.BigDecimal;
import java.util.List;

public final class IikoOrderDtos {
    private IikoOrderDtos() {}

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record CreateDeliveryRequest(
        String organizationId,
        String terminalGroupId,
        CreateOrderSettings createOrderSettings,
        OrderPayload order
    ) {}

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record CreateOrderSettings(
        Integer transportToFrontTimeout
    ) {}

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record OrderPayload(
        String id,
        String externalNumber,
        String phone,
        CustomerPayload customer,
        String orderTypeId,
        DeliveryPointPayload deliveryPoint,
        String comment,
        List<OrderItemPayload> items,
        List<PaymentPayload> payments
    ) {}

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record CustomerPayload(
        String name
    ) {}

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record DeliveryPointPayload(
        CoordinatesPayload coordinates,
        AddressPayload address,
        String comment
    ) {}

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record CoordinatesPayload(
        BigDecimal latitude,
        BigDecimal longitude
    ) {}

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record AddressPayload(
        StreetPayload street,
        String house,
        String flat,
        String entrance,
        String floor,
        String doorphone
    ) {}

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record StreetPayload(
        String name
    ) {}

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record OrderItemPayload(
        String productId,
        BigDecimal price,
        String type, // Usually "Product"
        BigDecimal amount,
        String comment
    ) {}

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record PaymentPayload(
        String paymentTypeKind, // "Cash", "Card", etc.
        BigDecimal sum,
        String paymentTypeId,
        Boolean isProcessedExternally
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record CreateDeliveryResponse(
        String correlationId,
        OrderInfo orderInfo
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record OrderInfo(
        String id,
        String externalNumber,
        String organizationId,
        Long timestamp,
        String creationStatus, // "InProgress", "Success", "Error"
        ErrorInfo errorInfo
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record ErrorInfo(
        String code,
        String message,
        String description
    ) {}

    // Command Status
    public record CommandStatusRequest(
        String organizationId,
        String correlationId
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record CommandStatusResponse(
        String state, // "InProgress", "Success", "Error"
        String errorDescription
    ) {}
}
