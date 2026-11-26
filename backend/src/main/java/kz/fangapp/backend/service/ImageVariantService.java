package kz.fangapp.backend.service;

import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.concurrent.TimeUnit;
import javax.imageio.ImageIO;
import kz.fangapp.backend.exception.ConflictException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

/**
 * Turns one uploaded photo into the three WebP renditions the clients ask for.
 *
 * <p>Java ships no WebP encoder, so encoding shells out to libwebp's {@code cwebp}
 * (installed in the runtime image — see Dockerfile). Decoding uses ImageIO for
 * JPEG/PNG and {@code dwebp} for WebP input, which ImageIO likewise cannot read.
 */
@Service
public class ImageVariantService {

    private static final Logger log = LoggerFactory.getLogger(ImageVariantService.class);

    /** ~80-85% is the quality band where WebP stops being visibly lossy for food photos. */
    private static final int WEBP_QUALITY = 82;
    private static final long CONVERT_TIMEOUT_SECONDS = 30;

    public enum Variant {
        /** Order lists, cart rows, mini previews — square crop so rows stay aligned. */
        SMALL("small", 150, 150, true),
        /** Menu grid and catalogue. */
        MEDIUM("medium", 600, 600, false),
        /** Dish detail card; 1200 on the long side. */
        LARGE("large", 1200, 1200, false);

        private final String suffix;
        private final int maxWidth;
        private final int maxHeight;
        private final boolean crop;

        Variant(String suffix, int maxWidth, int maxHeight, boolean crop) {
            this.suffix = suffix;
            this.maxWidth = maxWidth;
            this.maxHeight = maxHeight;
            this.crop = crop;
        }

        public String suffix() {
            return suffix;
        }
    }

    /**
     * @return WebP bytes per variant, in declaration order.
     */
    public Map<Variant, byte[]> render(byte[] source, String contentType) {
        BufferedImage original = decode(source, contentType);
        try {
            Map<Variant, byte[]> out = new LinkedHashMap<>();
            for (Variant variant : Variant.values()) {
                BufferedImage resized = variant.crop
                    ? cropToFill(original, variant.maxWidth, variant.maxHeight)
                    : scaleToFit(original, variant.maxWidth, variant.maxHeight);
                out.put(variant, encodeWebp(resized));
            }
            return out;
        } finally {
            original.flush();
        }
    }

    private BufferedImage decode(byte[] source, String contentType) {
        byte[] decodable = "image/webp".equals(contentType) ? webpToPng(source) : source;
        try {
            BufferedImage image = ImageIO.read(new java.io.ByteArrayInputStream(decodable));
            if (image == null) throw new ConflictException("Unreadable image file");
            return image;
        } catch (IOException e) {
            throw new ConflictException("Unreadable image file");
        }
    }

    /** Scales down to fit inside the box, preserving aspect ratio. Never upscales. */
    private BufferedImage scaleToFit(BufferedImage source, int maxWidth, int maxHeight) {
        double scale = Math.min(
            (double) maxWidth / source.getWidth(),
            (double) maxHeight / source.getHeight());
        if (scale >= 1.0) return source;
        int width = Math.max(1, (int) Math.round(source.getWidth() * scale));
        int height = Math.max(1, (int) Math.round(source.getHeight() * scale));
        return redraw(source, width, height, 0, 0, source.getWidth(), source.getHeight());
    }

    /** Center-crops to the target aspect ratio, then scales to exactly target size. */
    private BufferedImage cropToFill(BufferedImage source, int targetWidth, int targetHeight) {
        double targetRatio = (double) targetWidth / targetHeight;
        int cropWidth = source.getWidth();
        int cropHeight = (int) Math.round(cropWidth / targetRatio);
        if (cropHeight > source.getHeight()) {
            cropHeight = source.getHeight();
            cropWidth = (int) Math.round(cropHeight * targetRatio);
        }
        int x = (source.getWidth() - cropWidth) / 2;
        int y = (source.getHeight() - cropHeight) / 2;
        return redraw(source, targetWidth, targetHeight, x, y, cropWidth, cropHeight);
    }

    private BufferedImage redraw(
        BufferedImage source, int width, int height, int sx, int sy, int sw, int sh
    ) {
        // TYPE_INT_RGB: menu photos are opaque, and dropping the alpha channel keeps
        // cwebp from emitting a needlessly larger file.
        BufferedImage target = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = target.createGraphics();
        try {
            g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
            g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
            g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
            g.drawImage(source, 0, 0, width, height, sx, sy, sx + sw, sy + sh, null);
        } finally {
            g.dispose();
        }
        return target;
    }

    private byte[] encodeWebp(BufferedImage image) {
        Path in = null;
        Path out = null;
        try {
            in = Files.createTempFile("mazir-src-", ".png");
            out = Files.createTempFile("mazir-out-", ".webp");
            ImageIO.write(image, "png", in.toFile());
            run("cwebp", "-quiet", "-q", String.valueOf(WEBP_QUALITY),
                in.toString(), "-o", out.toString());
            return Files.readAllBytes(out);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        } finally {
            deleteQuietly(in);
            deleteQuietly(out);
        }
    }

    private byte[] webpToPng(byte[] source) {
        Path in = null;
        Path out = null;
        try {
            in = Files.createTempFile("mazir-src-", ".webp");
            out = Files.createTempFile("mazir-out-", ".png");
            Files.write(in, source);
            run("dwebp", "-quiet", in.toString(), "-o", out.toString());
            return Files.readAllBytes(out);
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        } finally {
            deleteQuietly(in);
            deleteQuietly(out);
        }
    }

    private void run(String... command) throws IOException {
        Process process;
        try {
            process = new ProcessBuilder(command).redirectErrorStream(true).start();
        } catch (IOException e) {
            throw new IllegalStateException(
                command[0] + " not found — install libwebp (apt-get install webp / brew install webp)", e);
        }
        try {
            String output = new String(process.getInputStream().readAllBytes());
            if (!process.waitFor(CONVERT_TIMEOUT_SECONDS, TimeUnit.SECONDS)) {
                process.destroyForcibly();
                throw new IllegalStateException(command[0] + " timed out");
            }
            if (process.exitValue() != 0) {
                log.warn("{} failed: {}", command[0], output);
                throw new ConflictException("Image conversion failed");
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException(command[0] + " interrupted", e);
        }
    }

    private void deleteQuietly(Path path) {
        if (path == null) return;
        try {
            Files.deleteIfExists(path);
        } catch (IOException e) {
            log.debug("Could not delete temp file {}", path, e);
        }
    }
}
