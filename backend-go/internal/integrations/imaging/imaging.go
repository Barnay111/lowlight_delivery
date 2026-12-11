// Package imaging turns one uploaded photo into the three WebP renditions the clients use:
// small (150×150 square crop) for cart/order rows, medium (fit 600) for the menu grid and
// large (fit 1200) for the detail card. JPEG/PNG/WebP are decoded natively; WebP encoding
// shells out to libwebp's cwebp (installed in the runtime image — see Dockerfile).
package imaging

import (
	"bytes"
	"context"
	"fmt"
	"image"
	"image/draw"
	"image/jpeg"
	"image/png"
	"log/slog"
	"os"
	"os/exec"
	"time"

	xdraw "golang.org/x/image/draw"
	"golang.org/x/image/webp"

	"lowlight/backend/internal/apperr"
)

// Quality ~80-85 is where WebP stops being visibly lossy for food photos.
const webpQuality = "82"

type Variant struct {
	Suffix              string
	MaxWidth, MaxHeight int
	Crop                bool
}

var Variants = []Variant{
	{Suffix: "small", MaxWidth: 150, MaxHeight: 150, Crop: true},
	{Suffix: "medium", MaxWidth: 600, MaxHeight: 600},
	{Suffix: "large", MaxWidth: 1200, MaxHeight: 1200},
}

type Rendition struct {
	Variant Variant
	WebP    []byte
}

// Render returns WebP bytes per variant, in Variants order.
func Render(ctx context.Context, source []byte, contentType string) ([]Rendition, error) {
	src, err := decode(source, contentType)
	if err != nil {
		return nil, apperr.Conflict("Unreadable image file")
	}
	out := make([]Rendition, 0, len(Variants))
	for _, v := range Variants {
		var img image.Image
		if v.Crop {
			img = cropToFill(src, v.MaxWidth, v.MaxHeight)
		} else {
			img = scaleToFit(src, v.MaxWidth, v.MaxHeight)
		}
		data, err := encodeWebP(ctx, img)
		if err != nil {
			return nil, err
		}
		out = append(out, Rendition{Variant: v, WebP: data})
	}
	return out, nil
}

func decode(source []byte, contentType string) (image.Image, error) {
	r := bytes.NewReader(source)
	switch contentType {
	case "image/webp":
		return webp.Decode(r)
	case "image/png":
		return png.Decode(r)
	default:
		return jpeg.Decode(r)
	}
}

// scaleToFit scales down to fit inside the box, preserving aspect ratio. Never upscales.
func scaleToFit(src image.Image, maxW, maxH int) image.Image {
	b := src.Bounds()
	scale := min(float64(maxW)/float64(b.Dx()), float64(maxH)/float64(b.Dy()))
	if scale >= 1 {
		return redraw(src, b.Dx(), b.Dy(), b)
	}
	w := max(1, int(float64(b.Dx())*scale+0.5))
	h := max(1, int(float64(b.Dy())*scale+0.5))
	return redraw(src, w, h, b)
}

// cropToFill center-crops to the target aspect ratio, then scales to exactly the target size.
func cropToFill(src image.Image, w, h int) image.Image {
	b := src.Bounds()
	ratio := float64(w) / float64(h)
	cropW := b.Dx()
	cropH := int(float64(cropW)/ratio + 0.5)
	if cropH > b.Dy() {
		cropH = b.Dy()
		cropW = int(float64(cropH)*ratio + 0.5)
	}
	x := b.Min.X + (b.Dx()-cropW)/2
	y := b.Min.Y + (b.Dy()-cropH)/2
	return redraw(src, w, h, image.Rect(x, y, x+cropW, y+cropH))
}

// redraw paints onto an opaque white RGBA canvas: menu photos are opaque, and dropping
// transparency keeps cwebp from emitting a needlessly larger file.
func redraw(src image.Image, w, h int, from image.Rectangle) image.Image {
	dst := image.NewRGBA(image.Rect(0, 0, w, h))
	draw.Draw(dst, dst.Bounds(), image.White, image.Point{}, draw.Src)
	xdraw.CatmullRom.Scale(dst, dst.Bounds(), src, from, xdraw.Over, nil)
	return dst
}

func encodeWebP(ctx context.Context, img image.Image) ([]byte, error) {
	in, err := os.CreateTemp("", "lowlight-src-*.png")
	if err != nil {
		return nil, err
	}
	defer os.Remove(in.Name())
	outPath := in.Name() + ".webp"
	defer os.Remove(outPath)
	if err := png.Encode(in, img); err != nil {
		in.Close()
		return nil, err
	}
	in.Close()

	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, "cwebp", "-quiet", "-q", webpQuality, in.Name(), "-o", outPath)
	output, err := cmd.CombinedOutput()
	if err != nil {
		if _, lookErr := exec.LookPath("cwebp"); lookErr != nil {
			return nil, fmt.Errorf("cwebp not found — install libwebp (apk add libwebp-tools / brew install webp): %w", lookErr)
		}
		slog.Warn("cwebp failed", "output", string(output), "err", err)
		return nil, apperr.Conflict("Image conversion failed")
	}
	return os.ReadFile(outPath)
}
