table 60189 "Store Dashboard Buffer"
{
    // Rows of the admin dashboard endpoints. Never stored: every call to an
    // endpoint works the figures out afresh from the registers, GRNs, purchase
    // orders and custody rows (see "Store Dashboard Mgt."). Each endpoint uses
    // the fields that apply to it and leaves the rest blank.
    Caption = 'Store Dashboard Buffer';
    TableType = Temporary;
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
        }
        field(10; Category; Enum "Store Dash. Category")
        {
            Caption = 'Category';
        }
        field(11; Activity; Enum "Store Dash. Activity")
        {
            Caption = 'Activity';
        }
        field(12; "Custody Status"; Enum "Store Dash. Custody Status")
        {
            Caption = 'Custody Status';
        }
        field(20; "Period Start"; Date)
        {
            Caption = 'Period Start';
        }
        field(21; Year; Integer)
        {
            Caption = 'Year';
        }
        field(22; Month; Integer)
        {
            Caption = 'Month';
        }
        field(23; "Period Name"; Text[20])
        {
            Caption = 'Period Name';
        }
        field(30; "Department Code"; Code[30])
        {
            Caption = 'Department Code';
        }
        field(31; "Department Name"; Text[100])
        {
            Caption = 'Department Name';
        }
        field(40; "Location Code"; Code[10])
        {
            Caption = 'Location Code';
        }
        field(41; "Location Name"; Text[100])
        {
            Caption = 'Location Name';
        }
        field(42; "Location Group"; Enum "Store Dash. Location Group")
        {
            Caption = 'Location Group';
        }
        field(50; "Class Code"; Code[20])
        {
            Caption = 'Class Code';
        }
        field(51; "Class Name"; Text[100])
        {
            Caption = 'Class Name';
        }
        field(52; "Type Code"; Code[10])
        {
            Caption = 'Type Code';
        }
        field(53; Description; Text[100])
        {
            Caption = 'Description';
        }
        field(54; Model; Text[100])
        {
            Caption = 'Model';
        }
        field(55; "Item No."; Code[20])
        {
            Caption = 'Item No.';
        }
        field(56; "Unit of Measure Code"; Code[10])
        {
            Caption = 'Unit of Measure';
        }
        field(60; Rank; Integer)
        {
            Caption = 'Rank';
        }
        field(70; "Item Count"; Integer)
        {
            Caption = 'Item Count';
        }
        field(71; Quantity; Decimal)
        {
            Caption = 'Quantity';
            DecimalPlaces = 0 : 5;
        }
        field(72; Amount; Decimal)
        {
            Caption = 'Amount';
            AutoFormatType = 1;
        }
        field(80; "Beginning Qty."; Decimal)
        {
            Caption = 'Beginning Qty.';
            DecimalPlaces = 0 : 5;
        }
        field(81; "Beginning Value"; Decimal)
        {
            Caption = 'Beginning Value';
            AutoFormatType = 1;
        }
        field(82; "Purchased Qty."; Decimal)
        {
            Caption = 'Purchased Qty.';
            DecimalPlaces = 0 : 5;
        }
        field(83; "Purchased Value"; Decimal)
        {
            Caption = 'Purchased Value';
            AutoFormatType = 1;
        }
        field(84; "Returned Qty."; Decimal)
        {
            Caption = 'Returned Qty.';
            DecimalPlaces = 0 : 5;
        }
        field(85; "Returned Value"; Decimal)
        {
            Caption = 'Returned Value';
            AutoFormatType = 1;
        }
        field(86; "Issued Qty."; Decimal)
        {
            Caption = 'Issued Qty.';
            DecimalPlaces = 0 : 5;
        }
        field(87; "Issued Value"; Decimal)
        {
            Caption = 'Issued Value';
            AutoFormatType = 1;
        }
        field(88; "Disposed Qty."; Decimal)
        {
            Caption = 'Disposed Qty.';
            DecimalPlaces = 0 : 5;
        }
        field(89; "Disposed Value"; Decimal)
        {
            Caption = 'Disposed Value';
            AutoFormatType = 1;
        }
        field(90; "Ending Qty."; Decimal)
        {
            Caption = 'Ending Qty.';
            DecimalPlaces = 0 : 5;
        }
        field(91; "Ending Value"; Decimal)
        {
            Caption = 'Ending Value';
            AutoFormatType = 1;
        }
        // Working figures for the movement endpoint: what came in and went out
        // after the period, used to wind today's balance back to the period end.
        field(92; "After In Qty."; Decimal)
        {
            Caption = 'After In Qty.';
        }
        field(93; "After In Value"; Decimal)
        {
            Caption = 'After In Value';
        }
        field(94; "After Out Qty."; Decimal)
        {
            Caption = 'After Out Qty.';
        }
        field(95; "After Out Value"; Decimal)
        {
            Caption = 'After Out Value';
        }
        field(100; "Date Filter"; Date)
        {
            Caption = 'Date Filter';
            FieldClass = FlowFilter;
        }
        field(101; "Period From"; Date)
        {
            Caption = 'Period From';
        }
        field(102; "Period To"; Date)
        {
            Caption = 'Period To';
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(RankKey; Rank)
        {
        }
        key(AmountKey; Amount)
        {
        }
        key(PeriodKey; Activity, Category, "Period Start", "Department Code")
        {
        }
    }
}
