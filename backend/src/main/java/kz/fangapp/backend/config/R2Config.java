package kz.fangapp.backend.config;

import java.net.URI;
import org.springframework.boot.autoconfigure.condition.ConditionalOnExpression;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import software.amazon.awssdk.auth.credentials.AwsBasicCredentials;
import software.amazon.awssdk.auth.credentials.StaticCredentialsProvider;
import software.amazon.awssdk.core.checksums.RequestChecksumCalculation;
import software.amazon.awssdk.core.checksums.ResponseChecksumValidation;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.S3Configuration;

@Configuration
@EnableConfigurationProperties(R2Properties.class)
public class R2Config {

    /**
     * R2 quirks this bean exists to absorb:
     * <ul>
     *   <li>region must be the literal "auto" — R2 has no regions but the SDK demands one;</li>
     *   <li>path-style addressing, since bucket-as-subdomain isn't served on the S3 endpoint;</li>
     *   <li>checksums only WHEN_REQUIRED — the SDK's default of sending CRC32 on every
     *       request is rejected by R2 on some operations.</li>
     * </ul>
     * Absent credentials the bean is simply not created, and ImageStorageService reports
     * a clear 409 instead of the app failing to start.
     */
    @Bean
    // Blank endpoint (docker-compose passes R2_ENDPOINT="" when unset) must also disable it;
    // @ConditionalOnProperty would treat "" as present.
    @ConditionalOnExpression("!'${mazir.r2.endpoint:}'.isBlank()")
    public S3Client r2Client(R2Properties properties) {
        return S3Client.builder()
            .endpointOverride(URI.create(properties.endpoint()))
            .region(Region.of("auto"))
            .credentialsProvider(StaticCredentialsProvider.create(
                AwsBasicCredentials.create(properties.accessKeyId(), properties.secretAccessKey())))
            .serviceConfiguration(S3Configuration.builder().pathStyleAccessEnabled(true).build())
            .requestChecksumCalculation(RequestChecksumCalculation.WHEN_REQUIRED)
            .responseChecksumValidation(ResponseChecksumValidation.WHEN_REQUIRED)
            .build();
    }
}
