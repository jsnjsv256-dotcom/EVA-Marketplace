import { useEffect } from 'react';
import { BrowserRouter, Route, Routes, useLocation } from 'react-router-dom';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { Toaster } from 'sonner';
import { AppShell } from '@/components/layout/app-shell';
import { RequireAuth, RequireDelivery, RequireFounder, RequireSeller, RequireStaff } from '@/components/auth-guards';
import { AuthProvider } from '@/hooks/use-auth';
import { CartProvider } from '@/hooks/use-cart';
import { LanguageProvider } from '@/lib/i18n';
import HomePage from '@/pages/home';
import MembershipsPage from '@/pages/memberships';
import WalletPage from '@/pages/wallet';
import TransferPage from '@/pages/transfer';
import AccountPage from '@/pages/account';
import SignInPage from '@/pages/signin';
import SignUpPage from '@/pages/signup';
import WelcomePage from '@/pages/welcome';
import ForgotPasswordPage from '@/pages/forgot-password';
import ResetPasswordPage from '@/pages/reset-password';
import FounderSetupPage from '@/pages/founder-setup';
import StaffInvitePage from '@/pages/staff-invite';
import StaffPage from '@/pages/staff';
import FounderPage from '@/pages/founder';
import SupportPage from '@/pages/support';
import NotificationsPage from '@/pages/notifications';
import MarketplacePage from '@/pages/marketplace';
import ProductPage from '@/pages/product';
import StorePage from '@/pages/store';
import CartPage from '@/pages/cart';
import CheckoutPage from '@/pages/checkout';
import OrdersPage from '@/pages/orders';
import OrderDetailPage from '@/pages/order-detail';
import ApplyPage from '@/pages/apply';
import SellerPage from '@/pages/seller';
import DeliveryPage from '@/pages/delivery';
import NotFoundPage from '@/pages/not-found';

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      retry: 1,
      refetchOnWindowFocus: false,
      staleTime: 15_000,
    },
  },
});

function ScrollToTop() {
  const { pathname } = useLocation();
  useEffect(() => {
    window.scrollTo({ top: 0, behavior: 'auto' });
  }, [pathname]);
  return null;
}

export default function App() {
  return (
    <QueryClientProvider client={queryClient}>
      <LanguageProvider>
        <BrowserRouter>
          <AuthProvider>
            <CartProvider>
              <ScrollToTop />
              <AppShell>
                <Routes>
                  <Route path="/" element={<HomePage />} />
                  <Route path="/marketplace" element={<MarketplacePage />} />
                  <Route path="/products/:productId" element={<ProductPage />} />
                  <Route path="/stores/:slug" element={<StorePage />} />
                  <Route path="/cart" element={<CartPage />} />
                  <Route path="/memberships" element={<MembershipsPage />} />
                  <Route
                    path="/checkout"
                    element={
                      <RequireAuth>
                        <CheckoutPage />
                      </RequireAuth>
                    }
                  />
                  <Route
                    path="/orders"
                    element={
                      <RequireAuth>
                        <OrdersPage />
                      </RequireAuth>
                    }
                  />
                  <Route
                    path="/orders/:orderId"
                    element={
                      <RequireAuth>
                        <OrderDetailPage />
                      </RequireAuth>
                    }
                  />
                  <Route
                    path="/apply"
                    element={
                      <RequireAuth>
                        <ApplyPage />
                      </RequireAuth>
                    }
                  />
                  <Route
                    path="/seller"
                    element={
                      <RequireSeller>
                        <SellerPage />
                      </RequireSeller>
                    }
                  />
                  <Route
                    path="/delivery"
                    element={
                      <RequireDelivery>
                        <DeliveryPage />
                      </RequireDelivery>
                    }
                  />
                  <Route
                    path="/wallet"
                    element={
                      <RequireAuth>
                        <WalletPage />
                      </RequireAuth>
                    }
                  />
                  <Route
                    path="/transfer"
                    element={
                      <RequireAuth>
                        <TransferPage />
                      </RequireAuth>
                    }
                  />
                  <Route
                    path="/account"
                    element={
                      <RequireAuth>
                        <AccountPage />
                      </RequireAuth>
                    }
                  />
                  <Route path="/signin" element={<SignInPage />} />
                  <Route path="/signup" element={<SignUpPage />} />
                  <Route path="/welcome" element={<WelcomePage />} />
                  <Route path="/forgot-password" element={<ForgotPasswordPage />} />
                  <Route path="/reset-password" element={<ResetPasswordPage />} />
                  <Route path="/founder-setup" element={<FounderSetupPage />} />
                  <Route path="/staff-invite" element={<StaffInvitePage />} />
                  <Route
                    path="/staff"
                    element={
                      <RequireStaff>
                        <StaffPage />
                      </RequireStaff>
                    }
                  />
                  <Route
                    path="/founder"
                    element={
                      <RequireFounder>
                        <FounderPage />
                      </RequireFounder>
                    }
                  />
                  <Route path="/support" element={<SupportPage />} />
                  <Route
                    path="/notifications"
                    element={
                      <RequireAuth>
                        <NotificationsPage />
                      </RequireAuth>
                    }
                  />
                  <Route path="*" element={<NotFoundPage />} />
                </Routes>
              </AppShell>
              <Toaster position="top-center" richColors closeButton toastOptions={{ className: 'font-sans' }} />
            </CartProvider>
          </AuthProvider>
        </BrowserRouter>
      </LanguageProvider>
    </QueryClientProvider>
  );
}
