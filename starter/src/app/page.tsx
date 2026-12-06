import { connection } from "next/server";
import { Suspense } from "react";
import { listParties } from "@/lib/parties";
import { requireUser } from "@/lib/session";
import { deletePartyAction, signOutAction } from "./actions";
import { PartyForm } from "./party-form";

export default function Home() {
  return (
    <main className="mx-auto flex max-w-3xl flex-col gap-8 p-6">
      <header className="flex items-center justify-between gap-4">
        <h1 className="text-3xl font-bold">Party Planner</h1>
        <Suspense>
          <UserMenu />
        </Suspense>
      </header>

      <section className="flex flex-col gap-3">
        <h2 className="text-xl font-semibold">Upcoming parties</h2>
        <Suspense fallback={<p>Loading…</p>}>
          <PartyList />
        </Suspense>
      </section>

      <section className="flex flex-col gap-3">
        <h2 className="text-xl font-semibold">Add a party</h2>
        <PartyForm />
      </section>
    </main>
  );
}

async function UserMenu() {
  const user = await requireUser();
  return (
    <form
      action={signOutAction}
      className="flex items-center gap-3 text-sm text-gray-600"
    >
      <span>{user.email}</span>
      <button
        type="submit"
        className="rounded border border-gray-300 px-3 py-1 hover:bg-gray-50"
      >
        Sign out
      </button>
    </form>
  );
}

async function PartyList() {
  // Read from the DB on every request (Cache Components would otherwise prerender this).
  await connection();
  await requireUser();
  const parties = await listParties();

  if (parties.length === 0) {
    return <p className="text-gray-500">No parties planned yet.</p>;
  }

  return (
    <ul className="divide-y divide-gray-200 rounded border border-gray-200">
      {parties.map((party) => (
        <li
          key={party.id}
          className="flex items-start justify-between gap-4 p-4"
        >
          <div>
            <p className="font-semibold">{party.name}</p>
            <p className="text-sm text-gray-600">
              {party.date} {party.time.slice(0, 5)} · {party.location}
            </p>
            {party.description && (
              <p className="mt-1 text-sm">{party.description}</p>
            )}
          </div>
          <form action={deletePartyAction.bind(null, party.id)}>
            <button
              type="submit"
              aria-label={`Delete ${party.name}`}
              className="rounded border border-red-300 px-3 py-1 text-sm text-red-700 hover:bg-red-50"
            >
              Delete
            </button>
          </form>
        </li>
      ))}
    </ul>
  );
}
