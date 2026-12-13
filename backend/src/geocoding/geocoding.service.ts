import { Injectable, Logger } from '@nestjs/common';

export interface Coordinates {
  lat: number;
  lng: number;
}

// The spec's "retrieve external data and use it meaningfully" integration.
// Uses OpenStreetMap's Nominatim — free, no API key/signup needed, which
// matters for three students with no budget. Its usage policy asks for an
// identifying User-Agent and at most ~1 request/second, both fine for a
// student project's volume (a doctor sets their clinic address rarely).
@Injectable()
export class GeocodingService {
  private readonly logger = new Logger('GeocodingService');

  async geocode(addressQuery: string): Promise<Coordinates | null> {
    if (!addressQuery.trim()) return null;

    try {
      const url = new URL('https://nominatim.openstreetmap.org/search');
      url.searchParams.set('q', addressQuery);
      url.searchParams.set('format', 'json');
      url.searchParams.set('limit', '1');

      const response = await fetch(url, {
        headers: { 'User-Agent': 'medigo-web-student-project (contact: team)' },
      });
      if (!response.ok) {
        this.logger.warn(
          `Nominatim returned ${response.status} for "${addressQuery}"`,
        );
        return null;
      }

      const results = (await response.json()) as { lat: string; lon: string }[];
      if (results.length === 0) return null;

      return { lat: Number(results[0].lat), lng: Number(results[0].lon) };
    } catch (err) {
      // A doctor's profile should still save even if the geocoding call
      // fails or times out — the clinic address itself isn't lost either
      // way, only the map pin.
      this.logger.warn(
        `Geocoding failed for "${addressQuery}": ${(err as Error).message}`,
      );
      return null;
    }
  }
}
