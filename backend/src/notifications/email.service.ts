import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';

export interface SendEmailParams {
  to: string;
  subject: string;
  html: string;
}

// The spec's "send data to / trigger an external action on an external
// service" integration. Uses Resend's plain REST API via the Node 22
// global fetch — no SDK dependency, matching "avoid unnecessary packages".
// With no EMAIL_API_KEY configured, this logs instead of sending, so
// booking/approval flows keep working in dev without any email account.
@Injectable()
export class EmailService {
  private readonly logger = new Logger('EmailService');
  private readonly apiKey?: string;
  private readonly from: string;

  constructor(private readonly config: ConfigService) {
    this.apiKey = this.config.get<string>('EMAIL_API_KEY') || undefined;
    this.from =
      this.config.get<string>('EMAIL_FROM') ?? 'MediGo <onboarding@resend.dev>';
  }

  async send(
    params: SendEmailParams,
  ): Promise<{ sent: boolean; reason?: string }> {
    if (!params.to) {
      return { sent: false, reason: 'No recipient email on file' };
    }
    if (!this.apiKey) {
      this.logger.warn(
        `EMAIL_API_KEY not set — would have emailed ${params.to}: "${params.subject}"`,
      );
      return { sent: false, reason: 'Email integration not configured yet' };
    }

    try {
      const response = await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${this.apiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          from: this.from,
          to: params.to,
          subject: params.subject,
          html: params.html,
        }),
      });
      if (!response.ok) {
        this.logger.error(`Resend API returned ${response.status}`);
        return {
          sent: false,
          reason: `Email provider error ${response.status}`,
        };
      }
      return { sent: true };
    } catch (err) {
      this.logger.error('Failed to send email', err as Error);
      return { sent: false, reason: 'Network error reaching email provider' };
    }
  }
}
