package kz.fangapp.backend.iiko.dto;

public record IikoSettingsDto(
    boolean enabled,
    String apiLogin,
    String organizationId,
    String terminalGroupId,
    String deliveryOrderTypeId,
    String pickupOrderTypeId,
    String cashPaymentTypeId,
    String cardPaymentTypeId
) {}
