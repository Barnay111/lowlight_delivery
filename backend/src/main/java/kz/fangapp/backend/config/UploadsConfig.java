package kz.fangapp.backend.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.ResourceHandlerRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/** Serves uploaded menu-item photos straight off local disk — no S3/MinIO in this
 * project yet, so this is the simplest thing that actually works end to end. */
@Configuration
public class UploadsConfig implements WebMvcConfigurer {

    private final String uploadsDir;

    public UploadsConfig(@Value("${mazir.uploads.dir}") String uploadsDir) {
        this.uploadsDir = uploadsDir;
    }

    @Override
    public void addResourceHandlers(ResourceHandlerRegistry registry) {
        registry.addResourceHandler("/uploads/**")
            .addResourceLocations("file:" + uploadsDir + "/");
    }
}
