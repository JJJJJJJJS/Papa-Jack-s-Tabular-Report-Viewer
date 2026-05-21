/**
 * @description Apex controller for the reportViewer LWC component.
 *              Provides report search (SOQL on the Report object) and
 *              synchronous report execution via the Reports namespace.
 *              Runs with sharing to respect the running user's record access.
 */
public with sharing class ReportViewerController {

    // ─────────────────────────────────────────────────────────────────────────
    // Public AuraEnabled methods
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * @description Returns up to 20 reports whose names contain searchTerm.
     *              Cacheable so the LWC framework can optimise server calls.
     * @param  searchTerm  The text to match against Report.Name (case-insensitive LIKE).
     * @return             List<ReportInfo> with id, name, folderName and format.
     */
    @AuraEnabled(cacheable=true)
    public static List<ReportInfo> searchReports(String searchTerm) {
        List<ReportInfo> results = new List<ReportInfo>();

        if (String.isBlank(searchTerm)) {
            return results;
        }

        // Bind variable prevents SOQL injection
        String likePattern = '%' + searchTerm + '%';

        for (Report r : [
            SELECT Id, Name, FolderName, Format
            FROM   Report
            WHERE  Name LIKE :likePattern
            ORDER BY Name
            LIMIT  20
        ]) {
            results.add(new ReportInfo(r.Id, r.Name, r.FolderName, r.Format));
        }

        return results;
    }

    /**
     * @description Runs a report synchronously and returns its structure and data.
     *              Not cacheable – every call re-executes the report so data is fresh.
     * @param  reportId      Salesforce Report record Id (15 or 18 char).
     * @param  filterColumn  Optional report column API name to add a runtime filter on
     *                       (e.g. 'ACCOUNT_ID'). Pass null to run without extra filter.
     * @param  filterValue   The value to match against filterColumn (e.g. a record Id).
     * @return               ReportResult containing column definitions, data rows and
     *                       active filter descriptions.
     */
    @AuraEnabled
    public static ReportResult runReport(String reportId, String filterColumn, String filterValue) {
        if (String.isBlank(reportId)) {
            throw new AuraHandledException('A Report ID is required.');
        }

        try {
            Reports.ReportResults results = String.isNotBlank(filterColumn) && String.isNotBlank(filterValue)
                ? runReportWithFilter(reportId, filterColumn, filterValue)
                : Reports.ReportManager.runReport(reportId, true);

            return buildResult(results);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * @description Describes the report, appends a runtime filter override, then runs it.
     *              This mirrors the "Filter By" behaviour of the standard Report Chart component.
     */
    private static Reports.ReportResults runReportWithFilter(
        String reportId,
        String filterColumn,
        String filterValue
    ) {
        Reports.ReportDescribeResult describe = Reports.ReportManager.describeReport(reportId);
        Reports.ReportMetadata metadata = describe.getReportMetadata();

        Reports.ReportFilter filter = new Reports.ReportFilter();
        filter.setColumn(filterColumn);
        filter.setOperator('equals');
        filter.setValue(filterValue);

        List<Reports.ReportFilter> existingFilters = metadata.getReportFilters();
        existingFilters.add(filter);
        metadata.setReportFilters(existingFilters);

        return Reports.ReportManager.runReport(reportId, metadata, true);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Private helpers
    // ─────────────────────────────────────────────────────────────────────────

    private static ReportResult buildResult(Reports.ReportResults results) {
        ReportResult result = new ReportResult();

        Reports.ReportMetadata          metadata    = results.getReportMetadata();
        Reports.ReportExtendedMetadata  extMeta     = results.getReportExtendedMetadata();
        Map<String, Reports.DetailColumn> colInfo   = extMeta.getDetailColumnInfo();

        result.reportName = metadata.getName();
        result.reportType = metadata.getReportType().getType();

        // ── Column definitions ───────────────────────────────────────────────
        result.columns = new List<ColumnInfo>();
        List<String> detailColumns = metadata.getDetailColumns();

        for (Integer i = 0; i < detailColumns.size(); i++) {
            String             colApiName = detailColumns[i];
            Reports.DetailColumn col      = colInfo.get(colApiName);

            if (col != null) {
                result.columns.add(
                    new ColumnInfo('col_' + i, col.getLabel(), col.getDataType().name())
                );
            }
        }

        // ── Active report filters ────────────────────────────────────────────
        result.filters = new List<FilterInfo>();
        Integer filterIdx = 0;

        for (Reports.ReportFilter rf : metadata.getReportFilters()) {
            String colApiName = rf.getColumn();
            // Map column API name to its human-readable label when available
            String colLabel = colInfo.containsKey(colApiName)
                ? colInfo.get(colApiName).getLabel()
                : colApiName;

            result.filters.add(
                new FilterInfo(colLabel, rf.getOperator(), rf.getValue(), filterIdx++)
            );
        }

        // ── Data rows ────────────────────────────────────────────────────────
        // Iterate every factMap entry; for tabular reports the only key is 'T!T'.
        // For summary reports each group level also contains ReportFactWithDetails.
        result.rows = new List<Map<String, String>>();
        Map<String, Reports.ReportFact> factMap = results.getFactMap();

        for (String key : factMap.keySet()) {
            Reports.ReportFact fact = factMap.get(key);

            if (fact instanceof Reports.ReportFactWithDetails) {
                Reports.ReportFactWithDetails details =
                    (Reports.ReportFactWithDetails) fact;

                for (Reports.ReportDetailRow row : details.getRows()) {
                    List<Reports.ReportDataCell> cells = row.getDataCells();
                    Map<String, String> rowMap = new Map<String, String>();

                    for (Integer i = 0; i < result.columns.size() && i < cells.size(); i++) {
                        // getLabel() returns the already-formatted display value
                        // (e.g. "$1,234.56" for currency, "50%" for percent)
                        rowMap.put(result.columns[i].fieldName, cells[i].getLabel());
                    }

                    result.rows.add(rowMap);
                }
            }
        }

        return result;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Inner wrapper classes (all properties @AuraEnabled for serialisation)
    // ─────────────────────────────────────────────────────────────────────────

    /** Lightweight descriptor returned by searchReports. */
    public class ReportInfo {
        @AuraEnabled public String id;
        @AuraEnabled public String name;
        @AuraEnabled public String folderName;
        @AuraEnabled public String format;

        public ReportInfo(String id, String name, String folderName, String format) {
            this.id         = id;
            this.name       = name;
            this.folderName = folderName;
            this.format     = format;
        }
    }

    /** Describes a single report column for lightning-datatable. */
    public class ColumnInfo {
        @AuraEnabled public String fieldName; // col_0, col_1, … (safe JS key)
        @AuraEnabled public String label;
        @AuraEnabled public String dataType;  // Reports.ColumnDataType enum name

        public ColumnInfo(String fieldName, String label, String dataType) {
            this.fieldName = fieldName;
            this.label     = label;
            this.dataType  = dataType;
        }
    }

    /** Human-readable summary of a single report filter condition. */
    public class FilterInfo {
        @AuraEnabled public String id;       // unique key for lwc for:each
        @AuraEnabled public String column;
        @AuraEnabled public String operator;
        @AuraEnabled public String value;
        @AuraEnabled public String label;    // "Column operator Value"

        public FilterInfo(String column, String operator, String value, Integer idx) {
            this.id       = String.valueOf(idx);
            this.column   = column;
            this.operator = operator;
            this.value    = value;
            this.label    = column + ' ' + operator + ' ' + value;
        }
    }

    /** Full result object returned by runReport. */
    public class ReportResult {
        @AuraEnabled public String             reportName;
        @AuraEnabled public String             reportType;
        @AuraEnabled public List<ColumnInfo>   columns;
        @AuraEnabled public List<FilterInfo>   filters;
        @AuraEnabled public List<Map<String, String>> rows;
    }
}
