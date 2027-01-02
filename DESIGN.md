---
name: Money Saver
description: Bold blocks of flat colour with forest green text, for a personal budget planner
colors:
  lime: "#87EA5C"
  on-lime: "#083400"
  papaya: "#FFBD89"
  cotton-candy: "#FFD5F0"
  ink: "#083400"
  muted-ink: "#58717A"
  canvas: "#FFFFFF"
  surface: "#FFFFFF"
  card-fill: "#F2F6EF"
  outline: "#DCE4D8"
  control-outline: "#58717A"
  quiet-bar: "#A3B39C"
  positive: "#008026"
  negative: "#CF2929"
  on-negative: "#FFFFFF"
  warning: "#9A6500"
  focus: "#0097C7"
  spending: "#2A0831"
  cover: "#87EA5C"
  on-cover: "#083400"
  on-cover-muted: "#1F4A17"
  cover-line: "#08340033"
  bills-fill: "#FFBD89"
  on-bills: "#083400"
  savings-fill: "#FFD5F0"
  on-savings: "#083400"
  ink-dark: "#F1F7EC"
  muted-ink-dark: "#A3B5A0"
  canvas-dark: "#0D150A"
  surface-dark: "#141E10"
  card-fill-dark: "#1A2616"
  outline-dark: "#2C3B27"
  control-outline-dark: "#7F9480"
  quiet-bar-dark: "#56694F"
  positive-dark: "#87EA5C"
  negative-dark: "#FF8A80"
  on-negative-dark: "#370305"
  warning-dark: "#FFC04D"
  focus-dark: "#4CC3EC"
  spending-dark: "#9C54B3"
  cover-dark: "#0E4A04"
  on-cover-dark: "#87EA5C"
  on-cover-muted-dark: "#C4E8B4"
  cover-line-dark: "#87EA5C33"
  bills-fill-dark: "#4A0A0D"
  on-bills-dark: "#FFBD89"
  savings-fill-dark: "#3B1145"
  on-savings-dark: "#FFD5F0"
typography:
  display:
    fontFamily: "League Spartan"
    fontSize: "96px"
    fontWeight: 900
    lineHeight: 0.8
    letterSpacing: "-2px"
  headline-large:
    fontFamily: "League Spartan"
    fontSize: "50px"
    fontWeight: 600
    lineHeight: "52px"
    letterSpacing: "-0.5px"
  headline-medium:
    fontFamily: "League Spartan"
    fontSize: "36px"
    fontWeight: 600
    lineHeight: "40px"
    letterSpacing: "-0.3px"
  headline-small:
    fontFamily: "League Spartan"
    fontSize: "28px"
    fontWeight: 600
    lineHeight: "32px"
    letterSpacing: "-0.18px"
  title-large:
    fontFamily: "League Spartan"
    fontSize: "25px"
    fontWeight: 600
    lineHeight: "28px"
    letterSpacing: "-0.12px"
  title-medium:
    fontFamily: "League Spartan"
    fontSize: "18px"
    fontWeight: 600
    lineHeight: "24px"
  title-small:
    fontFamily: "League Spartan"
    fontSize: "16px"
    fontWeight: 600
    lineHeight: "20px"
  body-large:
    fontFamily: "League Spartan"
    fontSize: "18px"
    fontWeight: 400
    lineHeight: "24px"
  body-medium:
    fontFamily: "League Spartan"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: "20px"
  body-small:
    fontFamily: "League Spartan"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: "16px"
  label-large:
    fontFamily: "League Spartan"
    fontSize: "16px"
    fontWeight: 600
    lineHeight: "20px"
  label-medium:
    fontFamily: "League Spartan"
    fontSize: "14px"
    fontWeight: 600
    lineHeight: "16px"
  label-small:
    fontFamily: "League Spartan"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: "16px"
rounded:
  bar: "2px"
  chart-bar: "4px"
  field: "28px"
  card: "32px"
  pill: "9999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "20px"
  xxl: "24px"
components:
  button-filled:
    backgroundColor: "{colors.lime}"
    textColor: "{colors.on-lime}"
    typography: "{typography.label-large}"
    rounded: "{rounded.pill}"
    padding: "14px 24px"
    height: "48px"
  button-filled-celebration:
    backgroundColor: "{colors.on-cover}"
    textColor: "{colors.cover}"
    rounded: "{rounded.pill}"
  button-filled-delete-account:
    backgroundColor: "{colors.negative}"
    textColor: "{colors.on-negative}"
    rounded: "{rounded.pill}"
  button-outlined:
    textColor: "{colors.ink}"
    typography: "{typography.label-large}"
    rounded: "{rounded.pill}"
    padding: "14px 24px"
    height: "48px"
  add-button:
    backgroundColor: "{colors.lime}"
    textColor: "{colors.on-lime}"
    rounded: "{rounded.pill}"
  choice-pill:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    typography: "{typography.label-large}"
    rounded: "{rounded.pill}"
    padding: "10px 8px"
  choice-pill-selected:
    backgroundColor: "{colors.lime}"
    textColor: "{colors.on-lime}"
    typography: "{typography.label-large}"
    rounded: "{rounded.pill}"
    padding: "10px 8px"
  field:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    rounded: "{rounded.field}"
    padding: "16px 24px"
  card:
    backgroundColor: "{colors.card-fill}"
    textColor: "{colors.ink}"
    rounded: "{rounded.card}"
    padding: "20px"
  month-cover:
    backgroundColor: "{colors.cover}"
    textColor: "{colors.on-cover}"
    rounded: "{rounded.card}"
    padding: "24px 24px 12px"
  bills-card:
    backgroundColor: "{colors.bills-fill}"
    textColor: "{colors.on-bills}"
    rounded: "{rounded.card}"
  savings-card:
    backgroundColor: "{colors.savings-fill}"
    textColor: "{colors.on-savings}"
    rounded: "{rounded.card}"
  navigation-bar:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.muted-ink}"
    height: "72px"
---

# Design System: Money Saver

This file describes how the app looks. Rules for writing the code are in `docs/ARCHITECTURE.md`, and what the product is for is in `PRODUCT.md`. The token values come from `lib/core/view/app_theme.dart`: change both together. Pixels here are Flutter logical pixels. A colour ending in `-dark` replaces the one with the same name in dark mode.

## Overview

**Creative North Star: "Flat Colour Blocks"**

Money Saver is made of bold blocks of flat colour with forest green text. The month's result is the loudest thing on the Overview: one large lime block with one large amount. The bills and savings cards each have a colour of their own, and every other card is a quiet green.

Inside the blocks, the app is plain and orderly. Rows are separated by ruled lines, amounts line up, and status is always written in words. Shapes are very round and nothing casts a shadow.

Dark mode is designed separately, not inverted. The lime block becomes forest green with lime text, and the bills and savings cards become deep red and deep purple with pale text.

**Key Characteristics:**

- Large flat colour blocks, used for a few important things
- Forest green text instead of black
- One font, League Spartan, with large semibold amounts
- Pill buttons and very round cards
- Ruled lines between rows, and no shadows

## Colors

Lime and forest green lead, with papaya and cotton candy marking two specific places.

### Primary

- **Lime** (`lime`): the main button, the add button, and the selected tab, pill or segment. The same in light and dark mode.
- **Forest green** (`on-lime`): everything that sits on lime.
- **Cover** (`cover`, `on-cover`, `on-cover-muted`, `cover-line`): the month's result, sign-in and a reached goal. Lime in light mode, forest green in dark mode.

### Secondary

- **Papaya** (`bills-fill`): the Bills card on the Overview.
- **Cotton candy** (`savings-fill`): the Savings goals card on the Overview.
- `papaya` and `cotton-candy` as fixed colours are only for the dots on the goal celebration.

### Status and charts

- **Positive** (`positive`): on track, goal progress, and income in lists and charts.
- **Warning** (`warning`): close to a limit, late, or better to wait.
- **Negative** (`negative`): over a limit, overdue, high risk, errors and deleting the account.
- **Spending** (`spending`): dark purple, for spending in the income and spending chart. Spending in a list stays in `ink`, because ordinary spending is not a problem.
- **Quiet bar** (`quiet-bar`): category bars other than the largest, which uses `ink`.

### Neutral

- **Ink** and **muted ink**: main text and supporting text.
- **Canvas** and **surface**: the screen, and the fields, sheets and bars on it.
- **Card fill**: ordinary cards.
- **Outline** and **control outline**: lines between rows, and the stronger edge of fields and buttons.
- **Focus**: the 2px edge of a focused field.

### Category colours

The user picks one of nine: Sage `#4D8B70`, Green `#34785B`, Blue `#4C7FA6`, Purple `#7A6BB0`, Pink `#A9628D`, Red `#C65B5B`, Orange `#D9824B`, Gold `#C29A3A` or Grey `#728077`. These are the saved values. Light mode draws Orange as `#B8652E` and Gold as `#997723`, because the saved ones are too faint there. Dark mode mixes in 25% white. They colour the category's icon, which appears with its name.

### Named Rules

**The Filled Lime Rule.** Fixed `lime` is only for filled areas under `on-lime`. On white its contrast is 1.5:1, too faint for text, icons or lines. In dark mode, use `positive` or `on-cover` for lime text.

**The Colour Plus Words Rule.** `positive`, `warning` and `negative` always come with an icon, a sign or words.

**The Two Modes Rule.** Every new colour has a light and a dark value, with contrast checked in both: at least 4.5:1 for text, and 3:1 for icons and chart colours that carry meaning.

## Typography

**Font:** League Spartan, bundled in `assets/fonts/`.

It is a geometric font with strong capitals and low small letters, so sizes run larger than usual. The bundled files are adjusted so text sits in the middle of its line and digits have equal width. Do not replace them with a plain download.

### Hierarchy

- **Display** (900, 96px): the app's name on sign-in and the amount of a reached goal. Its lines almost touch, and it shrinks to fit the width.
- **Headline large** (600, 50px): the month's result.
- **Headline medium** (600, 36px): the title of each tab.
- **Headline small** (600, 28px): the risk level in "Can I afford it?".
- **Title large** (600, 25px): titles of cards, sections and opened screens.
- **Title medium** (600, 18px): names and figures inside cards.
- **Body large** (400, 18px) and **body medium** (400, 16px): reading text.
- **Body small** (400, 14px, muted): explanations and notes.
- **Label large** (600, 16px): buttons and pills.

List rows use 17px titles and 15px supporting text. Tab labels and the chart's axis use 13px.

### Named Rules

**The Three Weights Rule.** Use 400 and 600. Use 900 only at display size.

**The Size 13 Rule.** Nothing is smaller than 13px.

## Layout

- **Spacing** goes in steps of 4. The usual gaps are 8 within a group, 12 between the Overview's shortcut cards, 16 between fields and cards, and 24 between sections. Cards have 20 of padding inside. Button and pill padding (14 and 10) and the 2px gap between chart bars are the exceptions.
- **Screen edges** are 24. Screens opened on top of home keep their content within 720.
- **Tabs** keep their content within 1040. Sign-in and other account forms stay within 440.
- **Navigation** is a bottom bar with five tabs below 1000 wide, and a 240-wide sidebar from there up.
- **Cards** stack in one column. Bills and savings sit side by side when there is 600 or more for them.
- **Space for the add button:** lists under it end with 96 of padding, so it never covers the last row.
- **Large amounts** shrink to fit on one line instead of being cut off.

## Elevation & Depth

Everything is flat. There are no shadows, gradients or blur, and surfaces are not tinted as they rise. Depth comes from the fill: a card is a different colour from the canvas. The bottom bar and sidebar are separated by a 1px `outline` line.

## Shapes

- **Cards, dialogs and sheets** have 32px corners. Sheets round only the top.
- **Fields** have 28px corners, so they look like pills at their usual height.
- **Buttons, choices and the selected tab** are pills.
- **Progress bars** are 4px thick with 2px corners. Chart bars have 4px corners at the top only.
- **Category badges** are 36px circles in a 12% tint of the category's colour.
- **Icons** are from [Phosphor](https://icon-sets.iconify.design/ph/), in `AppIcons`. Bold outlines are for actions, arrows and status, such as add, edit and "on track". Solid ones (`Fill`) are for things, such as categories, tabs and cards, and for the risk level.

## Components

### Buttons

Solid and simple, at least 48px high.

- **Filled:** lime, for the main action on a screen or in a form.
- **Outlined:** ink text with a `control-outline` edge, for the alternative.
- **Text:** ink, for small actions such as "See all", "Try again" and "Cancel".
- **Add button:** a lime pill with an icon and words, such as "Add transaction".
- **Exceptions:** the goal celebration swaps the cover colours, and "Delete account" is `negative`.
- While saving, a button is disabled so it cannot be pressed twice.

### Choices

- **Choice pill** (`ChoicePill`): one of a few options that are all in view. The selected pill is lime with a 2px `ink` edge, so it does not depend on seeing the lime. The edge of the others is 1px `control-outline`.
- **Segmented button:** two to four fixed options, such as income or expense. The selected part is lime.

### Cards

- **Month cover** (`MonthCover`): the signature block. It shows what is left over or overspent, a thin bar for the share of income spent, and income and spending on ruled lines. It becomes two columns from 560 wide.
- **Section card** (`SectionCard`): a title above its content on `card-fill`.
- **Ruled card** (`RuledCard`): rows with a line between them, indented 16 on both sides.
- **Shortcut cards:** one row on the Overview with an icon, a name, a line about the current state and an arrow. Bills and savings have their own colours. Every other one is quiet green.
- **Budget card and goal progress:** the amount "of" the total, a 4px bar, then an icon with the status in words.
- **Verdict cards:** an icon and a short verdict, such as "Better to wait" or "Moderate risk", followed by the reason in plain words.

### Fields

Filled with `surface`, with a 1px `control-outline` edge. A focused field has a 2px `focus` edge. Errors appear in the form as text.

### Sheets and dialogs

Most add and edit forms open in a sheet from the bottom. Dialogs are for confirming, for example a deletion, and for problems that have no open form to appear in.

### Navigation

The bottom bar is 72px high with an icon and a label for every tab. The selected icon sits on a lime pill, and its label is `ink`. The sidebar has rows at least 48px high and fills the whole selected row with lime.

### Transaction row

A category badge, the category's name, the note or date, and the amount. Income has a plus sign and is `positive`; spending has a minus sign and is `ink`.

### Charts

Income is `positive` and spending is `spending`. The two differ in lightness as well as hue. The amounts are always shown as text too.

### Empty states

A 32px muted icon, a title and one sentence, centred.

### Motion

Everyday motion is under 300ms: screens such as a verdict appear in 200ms, and old figures dim in 150ms while a new month loads. The goal celebration is the exception, with dots flying out over 700ms. With animations removed on the phone, motion takes no time at all.

## Do's and Don'ts

### Do:

- **Do** give a screen one main lime button.
- **Do** put new ordinary content on a quiet `card-fill` card.
- **Do** use ruled lines between rows of the same kind.
- **Do** write the status in words next to its colour.
- **Do** check new screens in light and dark mode and at a large text size.
- **Do** show that a change worked by closing the form and updating the screen.

### Don't:

- **Don't** use lime for text, icons or lines on a light surface.
- **Don't** add shadows, gradients or blur.
- **Don't** use weight 900 below display size, or any text below 13px.
- **Don't** use `papaya` or `cotton-candy` directly outside the celebration. Bills and savings use their own tokens.
- **Don't** colour ordinary spending red.
- **Don't** use snackbars, except for the Undo button after deleting a transaction.
- **Don't** use motion of 300ms or more, except at rare moments such as reaching a goal.
