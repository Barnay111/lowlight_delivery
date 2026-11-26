package kz.fangapp.backend.controller;

import java.io.IOException;
import java.util.Set;
import kz.fangapp.backend.dto.media.ImageVariants;
import kz.fangapp.backend.exception.ConflictException;
import kz.fangapp.backend.service.ImageStorageService;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

/**
 * Menu-item photo upload. The source file is converted to three WebP renditions and
 * published to Cloudflare R2 (see ImageStorageService); the response carries both the
 * {@code imageKey} to store on the menu item and the ready-to-use public URLs.
 *
 * <p>Staff-only in spirit: any authenticated user can call this, but the key is only
 * useful when pasted into a staff menu-item request, which is ownership-checked.
 */
@RestController
@RequestMapping("/api/v1/staff/upload")
public class UploadController {

    private static final Set<String> ALLOWED_TYPES = Set.of("image/jpeg", "image/png", "image/webp");
    private static final long MAX_BYTES = 10L * 1024 * 1024;

    private final ImageStorageService imageStorageService;

    public UploadController(ImageStorageService imageStorageService) {
        this.imageStorageService = imageStorageService;
    }

    public record UploadResponse(String imageKey, ImageVariants image) {}

    @PostMapping
    public UploadResponse upload(@RequestParam("file") MultipartFile file) throws IOException {
        if (file.isEmpty()) throw new ConflictException("Empty file");
        if (file.getSize() > MAX_BYTES) throw new ConflictException("File too large (max 10MB)");
        String contentType = file.getContentType();
        if (contentType == null || !ALLOWED_TYPES.contains(contentType)) {
            throw new ConflictException("Only JPEG/PNG/WebP images are allowed");
        }

        ImageStorageService.StoredImage stored = imageStorageService.store(file.getBytes(), contentType);
        return new UploadResponse(stored.key(), stored.variants());
    }
}
