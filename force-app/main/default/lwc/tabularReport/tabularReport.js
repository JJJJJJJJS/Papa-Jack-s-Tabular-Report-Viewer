import { LightningElement, api, track } from 'lwc';
import runReport from '@salesforce/apex/ReportViewerController.runReport';

export default class TabularReport extends LightningElement {

    // ── Public API ──────────────────────────────────────────────────────────

    /** Set in Lightning App Builder via the "Default Report ID" property. */
    @api reportId;

    /**
     * Automatically populated by Salesforce when placed on a Record Page.
     * Used as the filter value when filterColumn is configured.
     */
    @api recordId;

    /**
     * Report column API name to filter by the current record ID.
     * Set in App Builder (e.g. ACCOUNT_ID, OPPORTUNITY_ID).
     * Leave blank to run the report without an extra filter.
     */
    @api filterColumn;

    // ── Private tracked state ────────────────────────────────────────────────

    @track isLoading         = false;
    @track error;
    @track selectedReportName;
    @track tableColumns      = [];
    @track tableData         = [];
    @track activeFilters     = [];

    // ── Lifecycle ────────────────────────────────────────────────────────────

    connectedCallback() {
        const id = this._resolveId(this.reportId);
        if (id) {
            this._loadReportData(id);
        }
    }

    // ── Private helpers ──────────────────────────────────────────────────────

    _loadReportData(id) {
        this.isLoading          = true;
        this.error              = undefined;
        this.tableData          = [];
        this.tableColumns       = [];
        this.activeFilters      = [];
        this.selectedReportName = undefined;

        const filterValue = (this.filterColumn && this.recordId) ? this.recordId : null;

        runReport({
            reportId:     id,
            filterColumn: this.filterColumn || null,
            filterValue:  filterValue
        })
            .then(result => {
                this.selectedReportName = result.reportName;
                this.activeFilters      = result.filters || [];

                // All cell values come back as pre-formatted label strings
                // (currency symbols, % signs, date formats already applied),
                // so every column is rendered as plain text.
                this.tableColumns = (result.columns || []).map(col => ({
                    label:          col.label,
                    fieldName:      col.fieldName,
                    type:           'text',
                    wrapText:       true,
                    cellAttributes: { alignment: 'left' }
                }));

                this.tableData = (result.rows || []).map((row, idx) => ({
                    ...row,
                    __rowIndex: idx
                }));

                this.isLoading = false;
            })
            .catch(err => {
                this.error     = this._reduceError(err);
                this.isLoading = false;
            });
    }

    /**
     * Normalises the reportId value which App Builder may deliver in different
     * formats depending on whether it was typed manually or selected from the
     * datasource combobox.
     *
     * Handled formats:
     *   - Plain string:           '00OJ80000012u6tMAA'
     *   - Stringified DataRow:    '[{value=00OJ80000012u6tMAA}]'
     *   - Array of objects:       [{value: '00OJ80000012u6tMAA'}]
     *   - Single object:          {value: '00OJ80000012u6tMAA'}
     */
    _resolveId(raw) {
        if (!raw) return null;

        // Plain string — check if it already looks like a clean Salesforce ID
        if (typeof raw === 'string') {
            const trimmed = raw.trim();
            if (/^[a-zA-Z0-9]{15,18}$/.test(trimmed)) return trimmed;
            // Stringified format: "[{value=00OJ80000012u6tMAA}]"
            const match = trimmed.match(/value=([a-zA-Z0-9]{15,18})/);
            return match ? match[1] : trimmed;
        }

        // Array format: [{value: '00O...'}]
        if (Array.isArray(raw) && raw.length > 0) {
            const first = raw[0];
            return (typeof first === 'object' && first !== null) ? first.value : first;
        }

        // Object format: {value: '00O...'}
        if (typeof raw === 'object') return raw.value || null;

        return null;
    }

    /** Extracts a user-friendly message from an Apex or JS error. */
    _reduceError(err) {
        if (typeof err === 'string') return err;
        if (err?.body?.message)     return err.body.message;
        if (Array.isArray(err?.body) && err.body[0]?.message) return err.body[0].message;
        if (err?.message)           return err.message;
        return 'An unexpected error occurred. Please try again.';
    }

    // ── Computed getters (used by template) ──────────────────────────────────

    get cardTitle() {
        return this.selectedReportName || 'Tabular Report';
    }

    get hasData() {
        return this.tableData && this.tableData.length > 0;
    }

    get showNoResults() {
        return (
            !this.isLoading &&
            !this.error &&
            this.selectedReportName &&
            !this.hasData
        );
    }

    /** Show placeholder when no reportId has been configured. */
    get showEmptyState() {
        return (
            !this.isLoading &&
            !this.error &&
            !this._resolveId(this.reportId)
        );
    }

    get hasFilters() {
        return this.activeFilters && this.activeFilters.length > 0;
    }

    get rowCountLabel() {
        const count = this.tableData ? this.tableData.length : 0;
        return count === 1 ? '1 row' : `${count} rows`;
    }
}
