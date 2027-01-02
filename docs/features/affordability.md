# "Can I afford it?" and the financial helper

## Affordability

- `Affordability` holds the rules, in the app and without AI. Repayments under 40% of income are low risk, 40% and up is moderate, and 60% and up is high. Having less than nothing left is always high.
- Percentages are whole tenths, rounded down, so a figure never shows a limit it has not reached.
- The form starts with the averages from the last months in Reports. What the user enters is not saved or sent.

## Financial helper

- The Edge Function `supabase/functions/financial-helper/` holds the Gemini key. It accepts only percentages, a risk level and one of three ready-made questions, and builds the text for Gemini itself, so nobody can use it to send anything else.
- `count_advice_request()` allows each user 20 requests a day, shared with the wishlist chat. Calling it with the user's own token is also the check that they are signed in.
- `AdvicePresenter` sends nothing until the user agrees. The agreement is kept on the device, per account. `AppPresenters` passes it each new result, which clears the old answers.
- The function asks Google not to store the request, and logs only status codes. Errors are the codes `signed_out`, `invalid`, `daily_limit` and `unavailable`.
