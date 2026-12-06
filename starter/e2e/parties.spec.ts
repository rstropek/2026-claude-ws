import { expect, type Page, test } from "@playwright/test";
import { e2eUser } from "../playwright.config.ts";

async function signIn(page: Page) {
  await page.goto("/login");
  await page.getByLabel("Email").fill(e2eUser.email);
  await page.getByLabel("Password").fill(e2eUser.password);
  await page.getByRole("button", { name: "Sign in" }).click();
  await expect(page.getByRole("button", { name: "Sign out" })).toBeVisible();
}

test("redirects anonymous users to login and rejects a wrong password", async ({
  page,
}) => {
  await page.goto("/");
  await expect(page).toHaveURL(/\/login$/);

  await page.getByLabel("Email").fill(e2eUser.email);
  await page.getByLabel("Password").fill("wrong-password");
  await page.getByRole("button", { name: "Sign in" }).click();
  await expect(page.getByText("Invalid email or password")).toBeVisible();
});

test("add, reject duplicate date, and delete a party", async ({ page }) => {
  await signIn(page);

  await page.getByLabel("Name").fill("Christmas party");
  await page.getByLabel("Location").fill("Bei Udo");
  await page.getByLabel("Date").fill("2026-12-24");
  await page.getByLabel("Time").fill("18:30");
  await page.getByRole("button", { name: "Add party" }).click();

  const item = page
    .getByRole("listitem")
    .filter({ hasText: "Christmas party" });
  await expect(item).toContainText("2026-12-24 18:30 · Bei Udo");

  await page.getByLabel("Name").fill("Second party");
  await page.getByLabel("Location").fill("Bei Anna");
  await page.getByLabel("Date").fill("2026-12-24");
  await page.getByLabel("Time").fill("20:00");
  await page.getByRole("button", { name: "Add party" }).click();
  await expect(
    page.getByText("There is already a party on 2026-12-24"),
  ).toBeVisible();

  await item.getByRole("button", { name: "Delete Christmas party" }).click();
  await expect(page.getByText("No parties planned yet.")).toBeVisible();

  await page.getByRole("button", { name: "Sign out" }).click();
  await expect(page).toHaveURL(/\/login$/);
});
