import datetime
import os.path
import sys
import re
import csv
import json
import pprint
pp = pprint.PrettyPrinter(depth=4)
import urllib.request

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

# json api
apijsonrr = "https://api.raceresult.com/435361/ANPSEOUEK8L69XG3IRBDMQKV4SGIRHUN"


def main():
  """Loads every event of the calendar (deleted ones included) into 'events'."""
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
              showDeleted=True,  # needed to know which ids were deleted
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
    print(f"{RED}✖ Could not load the calendar: {error}{RESET}")
    sys.exit(1)


# Refer to the Python quickstart on how to setup the environment:
# https://developers.google.com/calendar/quickstart/python

if __name__ == "__main__":
  main()


# # if you need to delete all from this calendar do this
# for event in events:
#   if event.get("status") == "cancelled":
#     continue
#   try:
#     service.events().delete(calendarId=cID, eventId=event["id"], sendUpdates="none").execute()
#     print(f"{GREEN}✔ Deleted: {event.get('summary')}{RESET}")
#   except HttpError as error:
#     print(f"{RED}✖ Error: {error}{RESET}")


def to_google_date(d):
  """DD/MM/YYYY -> YYYY-MM-DD"""
  return re.sub(r"(\d\d)/(\d\d)/(\d\d\d\d)", r"\3-\2-\1", d)


# get the api from RR
with urllib.request.urlopen(apijsonrr) as url:
  data = json.load(url)

# build the events to push
# all info here https://developers.google.com/calendar/api/v3/reference/events/import
ndata = []
for item in data:
  ndata.append({
    "summary": item.get("Subject"),
    "description": item.get("Description"),
    "location": item.get("Location"),
    "start": {"date": to_google_date(item.get("Start Date"))},
    "end": {"date": to_google_date(item.get("End Date"))},
    # id have 5 character minimum, use the bib from the event
    "id": "{:05d}".format(item.get("Bib")),
    "reminders": {
      "useDefault": False,
      "overrides": [
        {"method": "popup", "minutes": 24 * 60 * 7},
        {"method": "popup", "minutes": 24 * 60 * 7 * 3},
      ],
    },
  })

# debug print
# pp.pprint(ndata)

# id -> status ("confirmed", "tentative" or "cancelled" = deleted)
existing = {e["id"]: e.get("status") for e in events}
# print("Events ids:")
# print("\n".join(existing))

for event in ndata:
  eid = event["id"]
  summary = event.get("summary") or "(no title)"
  try:
    if eid in existing:
      service.events().update(calendarId=cID, eventId=eid, body=event, sendUpdates="none").execute()
      if existing[eid] == "cancelled":
        print(f"{GREEN}♻ Restored: {summary} [{eid}]{RESET}")
      else:
        print(f"{GREEN}✔ Updated: {summary} [{eid}]{RESET}")
    else:
      service.events().insert(calendarId=cID, body=event, sendUpdates="none").execute()
      print(f"{GREEN}✚ Created: {summary} [{eid}]{RESET}")
  except HttpError as error:
    if error.resp.status in (404, 410):
      # permanently deleted -> do nothing
      print(f"{YELLOW}⚠ Skipped (permanently deleted): {summary} [{eid}]{RESET}")
    else:
      print(f"{RED}✖ Error on {summary} [{eid}]: {error}{RESET}")