# Changing tasks in the Tasks widget

## Why

You add tasks in a hurry, and want to fix the text or mark how urgent one is without opening the app they're in.
Until now that could only be chosen while adding a task (see `2026-12-10-ticktick-add-task-design.md`).

## Goals

- Pointing at a task shows a **pencil** beside the trash. It turns the row into a text box with the three flags.
- A click on the text does the same where it did nothing before (TickTick, Apple Reminders). In Todoist it still opens the task's page.
- **Return** saves. **Esc**, or a click elsewhere in the widget, leaves the task as it was.
- A flag sets the importance, whether there was one or not. A click on the chosen flag takes it away.
- An empty text isn't saved.
- The row changes at once. If the app refuses, the old one comes back with a short "not changed" note.

## Non-goals

- Dates, lists, tags and notes. They stay as they are.
- The other task apps: each needs its own handling, and some have no importance.

## Approaches

1. **In the row** (picked): uses the row and the flags that are already there.
2. A small window: it covers the other tasks.
3. A right-click menu: it can't change text.

## Design

- **TickTick:** `POST /open/v1/task/{id}`. The docs only say that `id` and `projectId` are required, not what happens to what's left out. So the whole task is read first and sent back with only the new text or importance put in.
- **Todoist:** `POST /api/v1/tasks/{id}` with only what's new.
- **Apple Reminders:** through EventKit, only what's new.
- Two changes to one task go out one after the other.
- A list that arrives while a change is on its way shows the changed task.
