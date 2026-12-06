"use client";

import { useActionState } from "react";
import { type CreatePartyState, createPartyAction } from "./actions";

const inputClass = "w-full rounded border border-gray-300 px-3 py-2";

export function PartyForm() {
  const [state, formAction, pending] = useActionState<
    CreatePartyState,
    FormData
  >(createPartyAction, {});

  return (
    <form action={formAction} className="grid gap-3 sm:grid-cols-2">
      <Field label="Name" name="name" errors={state.fieldErrors?.name}>
        <input id="name" name="name" required className={inputClass} />
      </Field>
      <Field
        label="Location"
        name="location"
        errors={state.fieldErrors?.location}
      >
        <input
          id="location"
          name="location"
          required
          placeholder="Bei Udo"
          className={inputClass}
        />
      </Field>
      <Field label="Date" name="date" errors={state.fieldErrors?.date}>
        <input
          id="date"
          name="date"
          type="date"
          required
          className={inputClass}
        />
      </Field>
      <Field label="Time" name="time" errors={state.fieldErrors?.time}>
        <input
          id="time"
          name="time"
          type="time"
          required
          className={inputClass}
        />
      </Field>
      <div className="sm:col-span-2">
        <Field
          label="Description"
          name="description"
          errors={state.fieldErrors?.description}
        >
          <textarea
            id="description"
            name="description"
            rows={2}
            className={inputClass}
          />
        </Field>
      </div>
      <div className="sm:col-span-2">
        <button
          type="submit"
          disabled={pending}
          className="rounded bg-blue-600 px-4 py-2 font-medium text-white hover:bg-blue-700 disabled:opacity-50"
        >
          {pending ? "Saving…" : "Add party"}
        </button>
      </div>
    </form>
  );
}

function Field({
  label,
  name,
  errors,
  children,
}: {
  label: string;
  name: string;
  errors?: string[];
  children: React.ReactNode;
}) {
  return (
    <div className="flex flex-col gap-1">
      <label htmlFor={name} className="text-sm font-medium">
        {label}
      </label>
      {children}
      {errors?.map((e) => (
        <p key={e} className="text-sm text-red-600">
          {e}
        </p>
      ))}
    </div>
  );
}
