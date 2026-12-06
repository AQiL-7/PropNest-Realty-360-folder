import { createElement } from 'lwc';
import UnitAvailabilityGrid from 'c/unitAvailabilityGrid';
import getUnits from '@salesforce/apex/UnitGridController.getUnits';
import getOpenOpportunities from '@salesforce/apex/UnitGridController.getOpenOpportunities';
import holdUnitForOpportunity from '@salesforce/apex/UnitGridController.holdUnitForOpportunity';

jest.mock(
    '@salesforce/apex/UnitGridController.getUnits',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

jest.mock(
    '@salesforce/apex/UnitGridController.getOpenOpportunities',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

jest.mock(
    '@salesforce/apex/UnitGridController.holdUnitForOpportunity',
    () => ({ default: jest.fn() }),
    { virtual: true }
);

const MOCK_TOWERS = [
    {
        towerName: 'T1',
        floors: [
            {
                floorNumber: 2,
                units: [
                    {
                        Id: 'a01000000000001',
                        Unit_Code__c: 'PRJ01-T1-0201',
                        Tower__c: 'T1',
                        Floor__c: 2,
                        Configuration__c: '3BHK',
                        Carpet_Area_in_sq_ft__c: 1480,
                        Facing__c: 'Lake',
                        Status__c: 'Available',
                        List_Price__c: 15000000
                    },
                    {
                        Id: 'a01000000000002',
                        Unit_Code__c: 'PRJ01-T1-0202',
                        Tower__c: 'T1',
                        Floor__c: 2,
                        Configuration__c: '2BHK',
                        Carpet_Area_in_sq_ft__c: 1080,
                        Facing__c: 'Garden',
                        Status__c: 'Sold',
                        List_Price__c: 11000000
                    }
                ]
            }
        ]
    }
];

const MOCK_OPPS = [{ Id: '006000000000001', Name: 'Buyer Deal', StageName: 'Site Visit Done' }];

describe('c-unit-availability-grid', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('renders units, filters client-side, and holds an available unit', async () => {
        const element = createElement('c-unit-availability-grid', {
            is: UnitAvailabilityGrid
        });
        element.recordId = 'a00000000000001';
        document.body.appendChild(element);

        getUnits.emit(MOCK_TOWERS);
        getOpenOpportunities.emit(MOCK_OPPS);
        await Promise.resolve();

        let buttons = element.shadowRoot.querySelectorAll('button.unit-cell');
        expect(buttons.length).toBe(2);

        // Client-side filter to 3BHK
        const configCombo = Array.from(element.shadowRoot.querySelectorAll('lightning-combobox')).find(
            (el) => el.name === 'configurationFilter'
        );
        configCombo.dispatchEvent(new CustomEvent('change', { detail: { value: '3BHK' } }));
        await Promise.resolve();

        buttons = element.shadowRoot.querySelectorAll('button.unit-cell');
        expect(buttons.length).toBe(1);

        // Click the Available unit and place hold
        buttons[0].click();
        await Promise.resolve();

        const oppCombo = Array.from(element.shadowRoot.querySelectorAll('lightning-combobox')).find(
            (el) => el.name === 'holdOpportunity'
        );
        oppCombo.dispatchEvent(new CustomEvent('change', { detail: { value: '006000000000001' } }));
        await Promise.resolve();

        holdUnitForOpportunity.mockResolvedValue(undefined);
        const toastHandler = jest.fn();
        element.addEventListener('lightning__showtoast', toastHandler);

        const holdBtn = element.shadowRoot.querySelector('lightning-button');
        holdBtn.click();
        await new Promise((resolve) => setTimeout(resolve, 0));

        expect(holdUnitForOpportunity).toHaveBeenCalledWith({
            opportunityId: '006000000000001',
            unitId: 'a01000000000001'
        });
        expect(toastHandler).toHaveBeenCalled();
    });
});
