import datetime
import os.path
import re
import csv
import json
import pprint
pp = pprint.PrettyPrinter(depth=4)
import urllib.request, json

from google.auth.transport.requests import Request
from google.oauth2.credentials import Credentials
from google_auth_oauthlib.flow import InstalledAppFlow
from googleapiclient.discovery import build
from googleapiclient.errors import HttpError

# Enable ANSI colors in the Windows console
os.system("")
GREEN = "\033[92m"
YELLOW = "\033[93m"
RED = "\033[91m"
RESET = "\033[0m"

# If modifying these scopes, delete the file token.json.
# All info here : https://developers.google.com/calendar/api/quickstart/python
SCOPES = ["https://www.googleapis.com/auth/calendar"]

# calendar ID
cID = "c68b1567d9cb7dcf87bd496cfdde9e473ea36c74499bc78db7ac1f653ba00865@group.calendar.google.com"


def main():
  """Loads all events of the calendar into the global 'events' list."""
  creds = None
  # The file token.json stores the user's access and refresh tokens, and is
  # created automatically when the authorization flow completes for the first
  # time.
  credipath = "C:\\Users\\doria\\Downloads\\secret\\credi.json"
  tokenpath = "C:\\Users\\doria\\Downloads\\secret\\tokenDori.json"

  if os.path.exists(tokenpath):
    creds = Credentials.from_authorized_user_file(tokenpath, SCOPES)
  # If there are no (valid) credentials available, let the user log in.
  if not creds or not creds.valid:
    if creds and creds.expired and creds.refresh_token:
      creds.refresh(Request())
    else:
      flow = InstalledAppFlow.from_client_secrets_file(
          credipath, SCOPES
      )
      creds = flow.run_local_server(port=0)
    # Save the credentials for the next run
    with open(tokenpath, "w") as token:
      token.write(creds.to_json())

  # need to set it global in order to use it outside the function
  global service, events
  events = []

  try:
    service = build("calendar", "v3", credentials=creds)

    # Call the Calendar API, reading every page of results
    page_token = None
    while True:
      events_result = (
          service.events()
          .list(
              calendarId=cID,
              singleEvents=True,
              orderBy="startTime",
              maxResults=2500,
              pageToken=page_token,
          )
          .execute()
      )
      events.extend(events_result.get("items", []))
      page_token = events_result.get("nextPageToken")
      if not page_token:
        break

  except HttpError as error:
    print(f"{RED}An error occurred: {error}{RESET}")


if __name__ == "__main__":
  main()


# if you need to delete all from this calendar do this
# pp.pprint(events)
for event in events:
  event_id = event.get("id")
  summary = event.get("summary", "(no title)")

  # already deleted -> nothing to do
  if event.get("status") == "cancelled":
    print(f"{YELLOW}⚠ Skipped (already deleted): {summary} [{event_id}]{RESET}")
    continue

  try:
    service.events().delete(calendarId=cID, eventId=event_id, sendUpdates="none").execute()
    print(f"{GREEN}✔ Deleted: {summary}{RESET}")
  except HttpError as error:
    if error.resp.status in (404, 410):
      # event was deleted in the meantime -> do nothing
      print(f"{YELLOW}⚠ Skipped (already deleted): {summary} [{event_id}]{RESET}")
    else:
      print(f"{RED}✖ Error deleting {summary} [{event_id}]: {error}{RESET}")