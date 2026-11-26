package kz.fangapp.backend.service;

import kz.fangapp.backend.config.R2Properties;
import kz.fangapp.backend.dto.media.ImageVariants;
import kz.fangapp.backend.service.ImageVariantService.Variant;
import org.springframework.stereotype.Component;

/**
 * Expands a stored image key into public R2 URLs.
 *
 * <p>Only the key ({@code dishes/<uuid>}) is persisted, never the URLs: the public
 * domain moves when the bucket is put behind a custom domain or CDN, and rewriting
 * every row at that point would be avoidable work.
 */
@Component
public class ImageUrlResolver {

    private final R2Properties properties;

    public ImageUrlResolver(R2Properties properties) {
        this.properties = properties;
    }

    /** Null for items that have no uploaded photo (or only a legacy imageUrl). */
    public ImageVariants variants(String imageKey) {
        if (imageKey == null || imageKey.isBlank()) return null;
        return new ImageVariants(
            url(imageKey, Variant.SMALL),
            url(imageKey, Variant.MEDIUM),
            url(imageKey, Variant.LARGE));
    }

    public String url(String imageKey, Variant variant) {
        return properties.publicBase() + "/" + objectKey(imageKey, variant);
    }

    /** {@code dishes/<uuid>} + SMALL -> {@code dishes/<uuid>_small.webp}. */
    public String objectKey(String imageKey, Variant variant) {
        return imageKey + "_" + variant.suffix() + ".webp";
    }
}
