/**
 * @description Dynamic picklist for the tabularReport LWC "Filter By Current Record"
 *              property in Lightning App Builder.
 *
 *              Salesforce calls this class at design time to populate the dropdown.
 *              It reads the page's object API name from the App Builder context,
 *              describes all ID and lookup (REFERENCE) fields on that object, and
 *              returns them as selectable options in the format ObjectApiName.FieldApiName
 *              — which is the exact format the Reports API expects for filter columns.
 *
 *              Only applies when configuring the component on a Lightning Record Page.
 *              App Pages and Home Pages receive only the "No filter" default option.
 */
global class ReportFilterFieldPicklist extends VisualEditor.DynamicPickList {

    private VisualEditor.DesignTimePageContext pageContext;

    global ReportFilterFieldPicklist(VisualEditor.DesignTimePageContext context) {
        this.pageContext = context;
    }

    global override VisualEditor.DataRow getDefaultValue() {
        return new VisualEditor.DataRow('-- No filter (show full report) --', '');
    }

    global override VisualEditor.DynamicPickListRows getValues() {
        VisualEditor.DynamicPickListRows rows = new VisualEditor.DynamicPickListRows();
        rows.addRow(new VisualEditor.DataRow('-- No filter (show full report) --', ''));

        if (pageContext == null) {
            return rows;
        }

        String entityName = pageContext.entityName;
        if (String.isBlank(entityName)) {
            return rows;
        }

        try {
            Schema.DescribeSObjectResult objDescribe =
                Schema.describeSObjects(new List<String>{ entityName })[0];

            // Collect label → filter-value pairs for ID and lookup fields only
            Map<String, String> labelToValue = new Map<String, String>();

            for (String fieldKey : objDescribe.fields.getMap().keySet()) {
                Schema.DescribeFieldResult fd =
                    objDescribe.fields.getMap().get(fieldKey).getDescribe();
                Schema.DisplayType dt = fd.getType();

                if (dt == Schema.DisplayType.ID || dt == Schema.DisplayType.REFERENCE) {
                    // Format: Invoice__c.Id  –  exactly what the Reports API filter expects
                    String filterValue = entityName + '.' + fd.getName();
                    String label       = fd.getLabel() + ' (' + filterValue + ')';
                    labelToValue.put(label, filterValue);
                }
            }

            // Sort options alphabetically by label
            List<String> sortedLabels = new List<String>(labelToValue.keySet());
            sortedLabels.sort();

            for (String label : sortedLabels) {
                rows.addRow(new VisualEditor.DataRow(label, labelToValue.get(label)));
            }

        } catch (Exception e) {
            // Graceful degradation: App Builder still opens; admin sees only the default row
        }

        return rows;
    }
}
