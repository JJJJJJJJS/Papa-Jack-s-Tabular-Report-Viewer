/**
 * @description Dynamic picklist for the tabularReport LWC "Default Report ID"
 *              property in Lightning App Builder.
 *
 *              Salesforce renders datasource-backed properties as a searchable
 *              combobox — as the admin types, the list filters in real time
 *              client-side. This class loads all reports the running user can
 *              access (up to 500, ordered by name) and returns them as options.
 *              The stored property value is the Report ID, so the LWC receives
 *              it directly with no translation needed.
 */
global class ReportPicklist extends VisualEditor.DynamicPickList {

    global ReportPicklist(VisualEditor.DesignTimePageContext context) {
        // Page context is not needed — reports are accessible regardless of page type
    }

    global override VisualEditor.DataRow getDefaultValue() {
        return new VisualEditor.DataRow('-- Select a Report --', '');
    }

    global override VisualEditor.DynamicPickListRows getValues() {
        VisualEditor.DynamicPickListRows rows = new VisualEditor.DynamicPickListRows();
        rows.addRow(new VisualEditor.DataRow('-- Select a Report --', ''));

        try {
            for (Report r : [
                SELECT Id, Name, FolderName, Format
                FROM   Report
                ORDER BY Name
                LIMIT  500
            ]) {
                // Label shown in the picker:  "Report Name  (Folder · Format)"
                // Value stored on the component: the Report ID
                String label = r.Name + '  (' + r.FolderName + ' · ' + r.Format + ')';
                rows.addRow(new VisualEditor.DataRow(label, r.Id));
            }
        } catch (Exception e) {
            // Graceful degradation: App Builder still opens with just the default row
        }

        return rows;
    }
}
