import { LoginForm } from "./login-form";

export default function LoginPage() {
  return (
    <main className="mx-auto flex max-w-sm flex-col gap-6 p-6">
      <h1 className="text-3xl font-bold">Party Planner</h1>
      <p className="text-gray-600">Sign in with the workshop demo account.</p>
      <LoginForm />
    </main>
  );
}
