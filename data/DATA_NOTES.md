# Data notes

## Real data
- **UCI Individual Household Electric Power Consumption** (Hebrail & Berard, 2012): 2,075,259 minute-level
  rows, 9 attributes (Date, Time, Global_active_power, Global_reactive_power, Voltage, Global_intensity,
  Sub_metering_1, Sub_metering_2, Sub_metering_3), December 2006 to November 2010, one household in Sceaux,
  France. About 1.25% of rows have missing measurements. Licence: CC BY 4.0.
  DOI: https://doi.org/10.24432/C58K54
- The original UCI download is stored unedited as a zip in data/raw/. A small sample of the first rows is in data/sample_uci_power.csv.
  
- **RURA tariffs:** the 2020 board decision (effective 21 January 2020) and the October 2025 public notice
  (effective 1 October 2025) are entered into TARIFF_VERSION and TARIFF_BAND from the official PDFs. Prices
  exclude VAT and the regulatory fee, so bills show the energy charge before VAT.

## Simulated data
- DISTRICT uses the 30 real district names of Rwanda. CUSTOMER (20 rows, named "Simulated customer 01" to "20") and METER (20 rows) are simulated.
- Real UCI readings (a 500-row extract, 21 December 2006, minutes 07:24 to 15:43, including the 2 rows with missing values) are loaded for meter VG-0001. The 19 other meters have simulated hourly readings.
- METER_READING for VG-0001 is derived: cumulative kWh (Global_active_power / 60, summed) at the last minute of each hour. BILL rows are generated from consecutive readings with the 2025 residential bands.
- Nothing is scaled: the values are used as in the UCI file.

## Limitations
The UCI household is French, so it provides a real consumption pattern, not Rwandan usage.

