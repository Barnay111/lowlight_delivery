package kz.fangapp.backend.dto.grouporder;

import java.math.BigDecimal;
import java.util.List;

public record GroupOrderResponse(
    String id,
    String cafeId,
    String hostUserId,
    String status,
    List<Item> items,
    BigDecimal total
) {
    public record Item(
        String id,
        String userId,
        String userName,
        String menuItemId,
        String menuItemName,
        BigDecimal price,
        int quantity
    ) {}
}
