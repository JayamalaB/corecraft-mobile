export interface CreateOrderParams {
  amount: number; // paise
  currency: string;
  receipt: string;
}

export interface PaymentOrder {
  id: string;
  amount: number;
  currency: string;
}

export interface PaymentProvider {
  createOrder(params: CreateOrderParams): Promise<PaymentOrder>;
  verifySignature(orderId: string, paymentId: string, signature: string): boolean;
}

// TODO: replace with Razorpay SDK
export class MockPaymentProvider implements PaymentProvider {
  async createOrder(params: CreateOrderParams): Promise<PaymentOrder> {
    return { id: `mock_order_${Date.now()}`, amount: params.amount, currency: params.currency };
  }
  verifySignature(_orderId: string, _paymentId: string, _signature: string): boolean {
    return true;
  }
}

export const paymentProvider: PaymentProvider = new MockPaymentProvider();
