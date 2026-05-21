# Tabular Report Viewer — Salesforce LWC

A lightweight Lightning Web Component that embeds any standard Salesforce report directly onto a Lightning Record Page, App Page, or Home Page.

## What it does

- Displays a tabular Salesforce report inside a Lightning card on any Lightning page
- Automatically shows the report's own name as the card title
- Shows all active report filters as badge pills above the data
- Renders all report columns with the pre-formatted values that Salesforce already applies (currency symbols, percentages, date formats, etc.)
- Shows a row count and a scrollable table for large result sets
- Handles loading, empty, and error states gracefully

## Example
<img width="1705" height="735" alt="Example" src="https://github.com/user-attachments/assets/0a7c5589-c673-4bcc-b24f-412511996387" />

## Configuration
<img width="1722" height="747" alt="Configuration" src="https://github.com/user-attachments/assets/ccd12b1e-07b9-4032-8919-b2a9a8dc3fb0" />

## Files included

```
force-app/
└── main/
    └── default/
        ├── classes/
        │   ├── ReportViewerController.cls           ← Apex backend
        │   └── ReportViewerController.cls-meta.xml
        └── lwc/
            └── tabularReport/
                ├── tabularReport.html               ← Component template
                ├── tabularReport.js                 ← Component controller
                ├── tabularReport.css                ← Scoped styles
                └── tabularReport.js-meta.xml        ← Metadata / App Builder config
```

## Requirements

- Salesforce org with **API version 62.0** or higher
- The Salesforce CLI (`sf`) — [install guide](https://developer.salesforce.com/tools/salesforcecli)
- The running user needs **View access** to the target report

## Deploy

Authenticate to your org first if you haven't already:

```bash
sf org login web --alias my-org
```

Then deploy both the Apex controller and the LWC in one command:

```bash
sf project deploy start \
  --source-dir "force-app/main/default/classes/ReportViewerController.cls" \
  --source-dir "force-app/main/default/classes/ReportViewerController.cls-meta.xml" \
  --source-dir "force-app/main/default/lwc/tabularReport" \
  --target-org "my-org" \
  --wait 15
```

## Configuration

1. Open **Lightning App Builder** in Setup
2. Edit (or create) any Lightning Record Page, App Page, or Home Page
3. Drag **Tabular Report** from the component panel onto the page
4. In the component properties panel, paste the **Report ID** into the **Default Report ID** field
   - You can find the Report ID in the URL when you open the report: `.../lightning/r/Report/<ID>/view`
5. Save and activate the page

## How to find a Report ID

Open the report in Salesforce. The URL will look like:

```
https://your-org.lightning.force.com/lightning/r/Report/00OXX000000XXXXX/view
```

The `00OXX000000XXXXX` part is the Report ID.

## Notes

- The Reports API runs reports **synchronously** with a maximum of **2,000 rows**. For larger reports, consider adding filters to limit the result set.
- Works with **Tabular** and **Summary** (detail rows) report types. Matrix and Joined reports will display available detail rows.
- All row data is displayed as plain text using the label values from the Reports API — no additional formatting is applied in the component.

## License

MIT
