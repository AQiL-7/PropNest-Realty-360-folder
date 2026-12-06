import { LightningElement, api, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getUnits from '@salesforce/apex/UnitGridController.getUnits';
import getOpenOpportunities from '@salesforce/apex/UnitGridController.getOpenOpportunities';
import holdUnitForOpportunity from '@salesforce/apex/UnitGridController.holdUnitForOpportunity';

const STATUS_CLASS_MAP = {
    Available: 'unit-cell unit-cell_available slds-box slds-box_x-small',
    Blocked: 'unit-cell unit-cell_blocked slds-box slds-box_x-small',
    Booked: 'unit-cell unit-cell_booked slds-box slds-box_x-small',
    Sold: 'unit-cell unit-cell_sold slds-box slds-box_x-small'
};

const CONFIG_OPTIONS = [
    { label: 'All Configurations', value: 'ALL' },
    { label: '1BHK', value: '1BHK' },
    { label: '2BHK', value: '2BHK' },
    { label: '3BHK', value: '3BHK' },
    { label: '4BHK', value: '4BHK' }
];

const FACING_OPTIONS = [
    { label: 'All Facings', value: 'ALL' },
    { label: 'Garden', value: 'Garden' },
    { label: 'Road', value: 'Road' },
    { label: 'Lake', value: 'Lake' },
    { label: 'Pool', value: 'Pool' }
];

export default class UnitAvailabilityGrid extends LightningElement {
    @api recordId;

    rawTowers = [];
    opportunityOptions = [];
    selectedConfiguration = 'ALL';
    selectedFacing = 'ALL';
    selectedUnit = null;
    selectedOpportunityId = '';
    isLoading = true;
    isHolding = false;
    errorMessage = '';

    wiredUnitsResult;
    wiredOppsResult;

    configOptions = CONFIG_OPTIONS;
    facingOptions = FACING_OPTIONS;

    @wire(getUnits, { projectId: '$recordId' })
    wiredUnits(result) {
        this.wiredUnitsResult = result;
        const { data, error } = result;
        this.isLoading = false;
        if (data) {
            this.rawTowers = data;
            this.errorMessage = '';
        } else if (error) {
            this.rawTowers = [];
            this.errorMessage = this.extractErrorMessage(error);
        }
    }

    @wire(getOpenOpportunities, { projectId: '$recordId' })
    wiredOpps(result) {
        this.wiredOppsResult = result;
        const { data } = result;
        if (data) {
            this.opportunityOptions = data.map((opp) => ({
                label: `${opp.Name} (${opp.StageName})`,
                value: opp.Id
            }));
        } else {
            this.opportunityOptions = [];
        }
    }

    get filteredTowers() {
        const towers = [];
        for (const tower of this.rawTowers) {
            const floors = [];
            for (const floor of tower.floors || []) {
                const matchingUnits = (floor.units || [])
                    .filter((u) => {
                        const cfgMatch =
                            this.selectedConfiguration === 'ALL' ||
                            u.Configuration__c === this.selectedConfiguration;
                        const facingMatch =
                            this.selectedFacing === 'ALL' ||
                            u.Facing__c === this.selectedFacing;
                        return cfgMatch && facingMatch;
                    })
                    .map((u) => this.decorateUnit(u));

                if (matchingUnits.length > 0) {
                    floors.push({
                        floorNumber: floor.floorNumber,
                        floorLabel: `Floor ${floor.floorNumber}`,
                        units: matchingUnits
                    });
                }
            }
            if (floors.length > 0) {
                towers.push({
                    towerName: tower.towerName,
                    floors
                });
            }
        }
        return towers;
    }

    get hasVisibleUnits() {
        return !this.isLoading && !this.errorMessage && this.filteredTowers.length > 0;
    }

    get isEmptyState() {
        return !this.isLoading && !this.errorMessage && this.filteredTowers.length === 0;
    }

    get isHoldDisabled() {
        return this.isHolding || !this.selectedOpportunityId || !this.selectedUnit?.isAvailable;
    }

    get hasOpenOpportunities() {
        return this.opportunityOptions.length > 0;
    }

    decorateUnit(u) {
        const status = u.Status__c || 'Available';
        const formattedPrice =
            u.List_Price__c !== undefined && u.List_Price__c !== null
                ? new Intl.NumberFormat('en-IN', {
                      style: 'currency',
                      currency: 'INR',
                      maximumFractionDigits: 0
                  }).format(u.List_Price__c)
                : 'Restricted';
        return {
            ...u,
            isAvailable: status === 'Available',
            formattedPrice,
            cellClass: STATUS_CLASS_MAP[status] || STATUS_CLASS_MAP.Available
        };
    }

    handleConfigChange(event) {
        this.selectedConfiguration = event.detail.value;
    }

    handleFacingChange(event) {
        this.selectedFacing = event.detail.value;
    }

    handleUnitClick(event) {
        const unitId = event.currentTarget.dataset.unitId;
        for (const tower of this.rawTowers) {
            for (const floor of tower.floors || []) {
                const found = (floor.units || []).find((u) => u.Id === unitId);
                if (found) {
                    this.selectedUnit = this.decorateUnit(found);
                    this.selectedOpportunityId = '';
                    return;
                }
            }
        }
    }

    handleCloseDetail() {
        this.selectedUnit = null;
        this.selectedOpportunityId = '';
    }

    handleOpportunityChange(event) {
        this.selectedOpportunityId = event.detail.value;
    }

    async handleHoldUnit() {
        if (this.isHoldDisabled) {
            return;
        }
        this.isHolding = true;
        try {
            await holdUnitForOpportunity({
                opportunityId: this.selectedOpportunityId,
                unitId: this.selectedUnit.Id
            });
            this.showToast(
                'Unit Held',
                `Unit ${this.selectedUnit.Unit_Code__c} is now Blocked for 7 days.`,
                'success'
            );
            this.selectedUnit = null;
            this.selectedOpportunityId = '';
            await Promise.all([
                refreshApex(this.wiredUnitsResult),
                refreshApex(this.wiredOppsResult)
            ]);
        } catch (error) {
            this.showToast('Unable to Hold Unit', this.extractErrorMessage(error), 'error');
        } finally {
            this.isHolding = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    extractErrorMessage(error) {
        if (error?.body?.message) {
            return error.body.message;
        }
        if (Array.isArray(error?.body?.pageErrors) && error.body.pageErrors.length > 0) {
            return error.body.pageErrors[0].message;
        }
        return error?.message || 'An unexpected error occurred.';
    }
}
