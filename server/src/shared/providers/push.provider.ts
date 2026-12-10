export interface PushPayload {
  title: string;
  body: string;
  data?: Record<string, string>;
}

export interface PushProvider {
  send(deviceToken: string, payload: PushPayload): Promise<void>;
  sendMulticast(deviceTokens: string[], payload: PushPayload): Promise<void>;
}

// TODO: replace with Firebase Admin SDK (FCM)
export class MockPushProvider implements PushProvider {
  async send(deviceToken: string, payload: PushPayload): Promise<void> {
    // eslint-disable-next-line no-console
    console.log('[PUSH MOCK] send', { deviceToken, payload });
  }
  async sendMulticast(deviceTokens: string[], payload: PushPayload): Promise<void> {
    // eslint-disable-next-line no-console
    console.log('[PUSH MOCK] multicast', { count: deviceTokens.length, payload });
  }
}

export const pushProvider: PushProvider = new MockPushProvider();
