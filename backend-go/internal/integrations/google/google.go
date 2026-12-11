// Package google verifies Google Sign-In ID tokens via Google's tokeninfo endpoint.
// Google itself checks the RS256 signature, issuer and expiry; the audience is pinned to our
// OAuth client so a token minted for a different app cannot be replayed against this backend.
package google

import (
	"context"
	"encoding/json"
	"net/http"
	"net/url"
	"time"

	"lowlight/backend/internal/apperr"
)

type Payload struct {
	Sub           string
	Email         string
	EmailVerified bool
	Name          string
}

type Verifier struct {
	audience string
	http     *http.Client
}

func NewVerifier(audience string) *Verifier {
	return &Verifier{audience: audience, http: &http.Client{Timeout: 10 * time.Second}}
}

func (v *Verifier) Verify(ctx context.Context, idToken string) (*Payload, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet,
		"https://oauth2.googleapis.com/tokeninfo?id_token="+url.QueryEscape(idToken), nil)
	if err != nil {
		return nil, err
	}
	resp, err := v.http.Do(req)
	if err != nil {
		e := apperr.InvalidToken("Invalid Google ID token")
		e.Cause = err
		return nil, e
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, apperr.InvalidToken("Invalid Google ID token")
	}
	var info struct {
		Sub           string `json:"sub"`
		Aud           string `json:"aud"`
		Email         string `json:"email"`
		EmailVerified string `json:"email_verified"`
		Name          string `json:"name"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&info); err != nil || info.Sub == "" {
		return nil, apperr.InvalidToken("Invalid Google ID token")
	}
	if v.audience == "" || info.Aud != v.audience {
		return nil, apperr.InvalidToken("Google ID token was issued for a different client")
	}
	return &Payload{Sub: info.Sub, Email: info.Email, EmailVerified: info.EmailVerified == "true", Name: info.Name}, nil
}
