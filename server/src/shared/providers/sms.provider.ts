export interface SmsProvider {
  sendOtp(phone: string, otp: string): Promise<void>;
}

// Mock implementation — logs OTP to console. Replace with MSG91 for production.
export class MockSmsProvider implements SmsProvider {
  async sendOtp(phone: string, otp: string): Promise<void> {
    // TODO: replace with real MSG91 integration
    // eslint-disable-next-line no-console
    console.log(`[SMS MOCK] OTP for ${phone}: ${otp}`);
  }
}

export const smsProvider: SmsProvider = new MockSmsProvider();
