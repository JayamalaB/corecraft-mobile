export interface UploadResult {
  key: string;
  url: string;
}

export interface StorageProvider {
  upload(key: string, buffer: Buffer, contentType: string): Promise<UploadResult>;
  getSignedUrl(key: string, expiresInSeconds?: number): Promise<string>;
  delete(key: string): Promise<void>;
}

// TODO: replace with AWS S3 SDK
export class MockStorageProvider implements StorageProvider {
  async upload(key: string, _buffer: Buffer, _contentType: string): Promise<UploadResult> {
    return { key, url: `https://mock-cdn.corecraft.in/${key}` };
  }
  async getSignedUrl(key: string, _expiresInSeconds = 900): Promise<string> {
    return `https://mock-cdn.corecraft.in/${key}?signed=1`;
  }
  async delete(_key: string): Promise<void> {}
}

export const storageProvider: StorageProvider = new MockStorageProvider();
