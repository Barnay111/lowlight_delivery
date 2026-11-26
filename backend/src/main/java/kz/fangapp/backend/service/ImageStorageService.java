package kz.fangapp.backend.service;

import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import kz.fangapp.backend.config.R2Properties;
import kz.fangapp.backend.dto.media.ImageVariants;
import kz.fangapp.backend.exception.ConflictException;
import kz.fangapp.backend.service.ImageVariantService.Variant;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import software.amazon.awssdk.core.sync.RequestBody;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;

/**
 * Publishes dish photos to Cloudflare R2.
 *
 * <p>Bytes never touch the database — rows keep only the returned key, and objects are
 * written with a one-year {@code Cache-Control} because every key carries a fresh UUID
 * and is therefore immutable.
 */
@Service
public class ImageStorageService {

    private static final Logger log = LoggerFactory.getLogger(ImageStorageService.class);

    private final Optional<S3Client> client;
    private final R2Properties properties;
    private final ImageVariantService variantService;
    private final ImageUrlResolver urlResolver;

    public ImageStorageService(
        Optional<S3Client> client,
        R2Properties properties,
        ImageVariantService variantService,
        ImageUrlResolver urlResolver
    ) {
        this.client = client;
        this.properties = properties;
        this.variantService = variantService;
        this.urlResolver = urlResolver;
    }

    /** Result of a successful upload: the key to persist plus the URLs to return. */
    public record StoredImage(String key, ImageVariants variants) {}

    public StoredImage store(byte[] source, String contentType) {
        S3Client s3 = client.filter(unused -> properties.isConfigured())
            .orElseThrow(() -> new ConflictException("Image storage is not configured"));

        String key = properties.keyPrefix() + "/" + UUID.randomUUID();
        Map<Variant, byte[]> renditions = variantService.render(source, contentType);

        renditions.forEach((variant, bytes) -> {
            String objectKey = urlResolver.objectKey(key, variant);
            s3.putObject(
                PutObjectRequest.builder()
                    .bucket(properties.bucket())
                    .key(objectKey)
                    .contentType("image/webp")
                    .cacheControl(properties.cacheControl())
                    .build(),
                RequestBody.fromBytes(bytes));
            log.debug("Uploaded {} ({} bytes) to R2", objectKey, bytes.length);
        });

        return new StoredImage(key, urlResolver.variants(key));
    }
}
