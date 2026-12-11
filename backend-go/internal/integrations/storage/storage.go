// Package storage publishes dish photos to Cloudflare R2 (S3-compatible). Rows keep only
// the key ("dishes/<uuid>"); public URLs are derived at read time, so moving the bucket
// behind a custom domain never requires rewriting rows.
package storage

import (
	"bytes"
	"context"
	"fmt"
	"log/slog"
	"net/url"
	"strings"

	"github.com/google/uuid"
	"github.com/minio/minio-go/v7"
	"github.com/minio/minio-go/v7/pkg/credentials"

	"lowlight/backend/internal/apperr"
	"lowlight/backend/internal/config"
	"lowlight/backend/internal/integrations/imaging"
)

// ImageVariants are the three public URLs of one photo.
type ImageVariants struct {
	Small  string `json:"small"`
	Medium string `json:"medium"`
	Large  string `json:"large"`
}

type Store struct {
	cfg    config.R2Config
	client *minio.Client // nil when R2 is not configured
}

func New(cfg config.R2Config) (*Store, error) {
	s := &Store{cfg: cfg}
	if !cfg.Configured() {
		return s, nil
	}
	endpoint, err := url.Parse(cfg.Endpoint)
	if err != nil {
		return nil, fmt.Errorf("R2_ENDPOINT: %w", err)
	}
	// R2 quirks: region is the literal "auto" and buckets are addressed path-style.
	s.client, err = minio.New(endpoint.Host, &minio.Options{
		Creds:        credentials.NewStaticV4(cfg.AccessKeyID, cfg.SecretAccessKey, ""),
		Secure:       endpoint.Scheme != "http",
		Region:       "auto",
		BucketLookup: minio.BucketLookupPath,
	})
	if err != nil {
		return nil, err
	}
	return s, nil
}

// Variants expands a stored key into public URLs; nil when there is no uploaded photo.
func (s *Store) Variants(imageKey *string) *ImageVariants {
	if imageKey == nil || strings.TrimSpace(*imageKey) == "" {
		return nil
	}
	return &ImageVariants{
		Small:  s.url(*imageKey, "small"),
		Medium: s.url(*imageKey, "medium"),
		Large:  s.url(*imageKey, "large"),
	}
}

func (s *Store) url(key, suffix string) string {
	return s.cfg.PublicBase() + "/" + objectKey(key, suffix)
}

// objectKey: "dishes/<uuid>" + small -> "dishes/<uuid>_small.webp".
func objectKey(key, suffix string) string { return key + "_" + suffix + ".webp" }

// StoreImage converts the photo to WebP renditions and uploads them; returns the key.
func (s *Store) StoreImage(ctx context.Context, source []byte, contentType string) (string, *ImageVariants, error) {
	if s.client == nil {
		return "", nil, apperr.Conflict("Image storage is not configured")
	}
	key := s.cfg.KeyPrefix + "/" + uuid.NewString()
	renditions, err := imaging.Render(ctx, source, contentType)
	if err != nil {
		return "", nil, err
	}
	for _, r := range renditions {
		obj := objectKey(key, r.Variant.Suffix)
		_, err := s.client.PutObject(ctx, s.cfg.Bucket, obj, bytes.NewReader(r.WebP), int64(len(r.WebP)),
			minio.PutObjectOptions{ContentType: "image/webp", CacheControl: s.cfg.CacheControl})
		if err != nil {
			return "", nil, fmt.Errorf("upload %s: %w", obj, err)
		}
		slog.Debug("Uploaded to R2", "key", obj, "bytes", len(r.WebP))
	}
	return key, s.Variants(&key), nil
}
