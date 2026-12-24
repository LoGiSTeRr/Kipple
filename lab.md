# Lab results, renaming with the next release, macOS 26.7.3 (25G342), arm64, 2026-12-24

## prepare

[notice] To update, run: /Users/runner/lab/py/bin/python3.15 -m pip install --upgrade pip
warning: The `fitz` API is deprecated and will be removed in future. Use `import pymupdf` instead.
/Users/runner/lab/made:
bank-statement.pdf
doctors-letter.pdf
kitchen-receipt.pdf
lease.pdf
manual.pdf
payslip.pdf
train-ticket.pdf

/Users/runner/lab/other:
form-w9.pdf
locked-invoice.pdf
paper-attention.pdf

/Users/runner/lab/real:
AmazonWebServices.pdf
AzureInterior.pdf
coolblue1.pdf
coolblue2.pdf
FlipkartInvoice.pdf
free_fiber.pdf
NetpresseInvoice.pdf
oyo.pdf
QualityHosting.pdf
saeco.pdf

/Users/runner/lab/scans:
aws-invoice.pdf
doctors-letter-poor.pdf
german-invoice.pdf
receipt-sideways.pdf
receipt-straight.pdf
receipt-tilted.pdf

## rename

document(1).pdf = real/AmazonWebServices.pdf
document(2).pdf = real/AzureInterior.pdf
document(3).pdf = real/coolblue1.pdf
document(4).pdf = real/coolblue2.pdf
document(5).pdf = real/FlipkartInvoice.pdf
document(6).pdf = real/free_fiber.pdf
document(7).pdf = real/NetpresseInvoice.pdf
document(8).pdf = real/oyo.pdf
document(9).pdf = real/QualityHosting.pdf
document(10).pdf = real/saeco.pdf
document(11).pdf = made/bank-statement.pdf
document(12).pdf = made/doctors-letter.pdf
document(13).pdf = made/kitchen-receipt.pdf
document(14).pdf = made/lease.pdf
document(15).pdf = made/manual.pdf
document(16).pdf = made/payslip.pdf
document(17).pdf = made/train-ticket.pdf
document(18).pdf = scans/aws-invoice.pdf
document(19).pdf = scans/doctors-letter-poor.pdf
document(20).pdf = scans/german-invoice.pdf
document(21).pdf = scans/receipt-sideways.pdf
document(22).pdf = scans/receipt-straight.pdf
document(23).pdf = scans/receipt-tilted.pdf
document(24).pdf = other/form-w9.pdf
document(25).pdf = other/locked-invoice.pdf
document(26).pdf = other/paper-attention.pdf

[49/51] Linking tool
[50/51] Applying tool
Build complete! (35.84s)
2026-12-24 02:14:06.004 tool[2235:10637] Drawing a PDFPage when its PDFDocument is nil is unsupported.
IOServiceMatchingfailed for: AppleM2ScalerParavirtDriver
document(1).pdf | Amazon Web Services invoice $4.11 2014-08-03.pdf | Invoices | ready | invoice 1.00 | Mentions "invoice" and "invoice number"; Found a total; Found who it's from
document(10).pdf | Invoice €49.99 2022-09-08.pdf | Invoices | ready | invoice 1.00 | Mentions "invoice" and "factuur"; Found a total
document(11).pdf | Harbour Bank statement 2026-11-01.pdf | Bank statements | ready | bankStatement 1.00 | Mentions "account statement" and "opening balance"; Found who it's from
document(12).pdf | Riverside Clinic medical letter 2026-10-09.pdf | Health | ready | medical 0.85 | Mentions "clinic"; Found who it's from
document(13).pdf | Mill Lane Hardware receipt £33.49 2026-08-12.pdf | Receipts | ready | receipt 1.00 | Mentions "receipt"; Found a total; Found who it's from
document(14).pdf | Contract 2026-05-04.pdf | Contracts | ready | contract 1.00 | Mentions "agreement" and "signed by"
document(15).pdf | document(15).pdf | Papers | nameKept | document 0.55 | 
document(16).pdf | Brightwell Studio payslip 2026-11-27.pdf | Payslips | ready | payslip 1.00 | Mentions "payslip" and "gross pay"; Found who it's from
document(17).pdf | Northline Railways ticket 2027-03-12.pdf | Travel | ready | ticket 1.00 | Mentions "e-ticket"; Found who it's from
document(18).pdf | Amazon Web Services invoice $4.11 2014-08-03 2.pdf | Invoices | ready | invoice 1.00 | Mentions "invoice" and "invoice number"; Found a total; Found who it's from
document(19).pdf | Riverside Clinic medical letter.pdf | Health | ready | medical 0.75 | Mentions "clinic"; Found who it's from
document(2).pdf | Azure Interior invoice $279.84 2023-03-20.pdf | Invoices | ready | invoice 1.00 | Mentions "invoice" and "invoice date"; Found a total; Found who it's from
document(20).pdf | QualityHosting invoice 2014-05-07.pdf | Invoices | ready | invoice 1.00 | Mentions "rechnung" and "rechnungsnr"; Found who it's from
document(21).pdf | Mill Lane Hardware receipt £33.49 2026-08-12 2.pdf | Receipts | ready | receipt 1.00 | Mentions "receipt" and "total paid"; Found a total; Found who it's from
document(22).pdf | Mill Lane Hardware receipt £33.49 2026-08-12 3.pdf | Receipts | ready | receipt 1.00 | Mentions "receipt" and "total paid"; Found a total; Found who it's from
document(23).pdf | Mill Lane Hardware receipt 2026-12-08.pdf | Receipts | ready | receipt 1.00 | Mentions "receipt" and "total paid"; Found who it's from
document(24).pdf | document(24).pdf | Taxes | nameKept | tax 0.90 | Mentions "tax return" and "internal revenue service"
document(25).pdf | document(25).pdf | in | notSure | document 0.30 | 
document(26).pdf | document(26).pdf | Papers | nameKept | document 0.55 | 
document(3).pdf | Coolblue invoice €717.97 2014-04-19.pdf | Invoices | ready | invoice 1.00 | Mentions "factuur" and "factuurnummer"; Found a total; Found who it's from
document(4).pdf | Coolblue invoice €4,904.94 2014-03-29.pdf | Invoices | ready | invoice 1.00 | Mentions "factuur" and "factuurnummer"; Found a total; Found who it's from
document(5).pdf | WS Retail Services invoice ₹319.00 2015-10-20.pdf | Invoices | ready | invoice 1.00 | Mentions "invoice" and "invoice no"; Found a total; Found who it's from
document(6).pdf | Free invoice €29.99 2015-07-02.pdf | Invoices | ready | invoice 1.00 | Mentions "facture" and "facture n°"; Found a total; Found who it's from
document(7).pdf | Netpresse invoice €56.02 2022-11-28.pdf | Invoices | ready | invoice 1.00 | Mentions "facture" and "facture n°"; Found a total; Found who it's from
document(8).pdf | Oravel Stays receipt ₹1,939.00 2017-12-31.pdf | Receipts | ready | receipt 1.00 | Mentions "receipt" and "payment received"; Found a total; Found who it's from
document(9).pdf | QualityHosting invoice €34.73 2014-05-07.pdf | Invoices | ready | invoice 1.00 | Mentions "rechnung" and "rechnungsnummer"; Found a total; Found who it's from
took 14.0 s for 26 files

Spotlight and PDF titles:
AmazonWebServices.pdf: (null)
AzureInterior.pdf: (null)
coolblue1.pdf: (null)
coolblue2.pdf: (null)
FlipkartInvoice.pdf: (null)
free_fiber.pdf: (null)
NetpresseInvoice.pdf: (null)
oyo.pdf: (null)
QualityHosting.pdf: (null)
saeco.pdf: (null)
form-w9.pdf: (null)
locked-invoice.pdf: (null)
paper-attention.pdf: (null)

## score

[49/51] Linking tool2
[50/51] Applying tool2
Build complete! (40.73s)
150 invoices
sender {'right': 135, 'WRONG': 5, 'none': 10}
total {'right': 107, 'none': 32, 'WRONG': 11}
date {'right': 127, 'none': 5, 'WRONG': 18}
kind {'invoice': 145, 'document': 5}
date | WRONG | 20140131 | 20141108 | 1 | acme_invoice-42_ZUGFeRD.pdf
date | WRONG | 20140519 |  | 1 | MustangGnuaccountingBeispielRE-20140519_499.pdf
date | WRONG | 20140522 |  | 1 | MustangGnuaccountingBeispielRE-20140522_501.pdf
date | WRONG | 20151008 | 20141008 | 4 | MustangGnuaccountingBeispielRE-20151008_504.pdf
date | WRONG | 20190125 | 20171113 | 1 | sample_inofficial_20190125_atgp_factur-x_v_1_0.pdf
date | WRONG | 20190610 | 20201121 | 2 | MustangGnuaccountingBeispielRE-20201121_508_withBOM.pdf
date | WRONG | 20200324 | 20180305 | 1 | zugferd_2p1_EN16931_Gutschrift.pdf
date | WRONG | 20200324 | 20180311 | 1 | zugferd_2p1_EN16931_Kraftfahrversicherung_Bruttopreise.pdf
date | WRONG | 20200324 | 20180418 | 1 | zugferd_2p1_EN16931_Sachversicherung_berechneter_Steuersatz.pdf
date | WRONG | 20200324 | 20181031 | 1 | zugferd_2p1_EN16931_Innergemeinschaftliche_Lieferungen.pdf
date | WRONG | 20200324 | 20181206 | 1 | zugferd_2p1_EN16931_Haftpflichtversicherung_Versicherungssteuer.pdf
date | WRONG | 20200324 | 20191113 | 1 | zugferd_2p1_BASIC-WL_Buchungshilfe.pdf
date | WRONG | 20200324 | 20200305 | 1 | zugferd_2p1_MINIMUM_Buchungshilfe.pdf
date | WRONG | 20250825 |  | 1 | FX-With-UBL-REC50304330.pdf
date | none |  | 19970107 | 2 | ZUGFeRD_2.0_fully_compliant_complete.pdf
date | none |  | 20180916 | 3 | EN16931_Rechnungskorrektur.pdf
sender | WRONG | Acme | Seller Inc. | 1 | acme_invoice-42_ZUGFeRD.pdf
sender | WRONG | Bei Spiel | Au bon moulin | 1 | sample_inofficial_20190125_atgp_factur-x_v_1_0.pdf
sender | WRONG | Bei Spiel | usegroup Inh. Jochen Stärk | 1 | MustangGnuaccountingBeispielRE-20140519_499.pdf
sender | WRONG | Factoring | Lieferant GmbH | 2 | EN16931_AbweichenderZahlungsempf.pdf
sender | none |  | Die Vordefinierte Firma | 2 | ZUGFeRD_2.0_fully_compliant_complete.pdf
sender | none |  | Lieferant GmbH | 2 | EN16931_Reisekostenabrechnung.pdf
sender | none |  | MUSTERLIEFERANT GMBH | 3 | EN16931_Rechnungskorrektur.pdf
sender | none |  | Physiotherapeutin | 3 | EN16931_Physiotherapeut.pdf
total | WRONG | 0.1 | -8.79 | 3 | ZUGFeRD_1p0_BASIC_Rechnungskorrektur.pdf
total | WRONG | 1589.8 | 119 | 1 | acme_invoice-42_ZUGFeRD.pdf
total | WRONG | 300 | 220.00 | 1 | ZUGFeRD_1p0_COMFORT_Kraftfahrversicherung_Bruttopreise.pdf
total | WRONG | 3547.77 |  | 1 | FX-With-UBL-REC50304330.pdf
total | WRONG | 406.82 | 571.04 | 1 | MustangGnuaccountingBeispielRE-20150613_503.pdf
total | WRONG | 440 | 220.00 | 3 | EN16931_Kraftfahrversicherung_Bruttopreise.pdf
total | WRONG | 571.04 | 671.15 | 1 | sample_inofficial_20190125_atgp_factur-x_v_1_0.pdf
total | none |  | -233.47 | 3 | Avoir_FR_type380_BASIC.pdf
total | none |  | -8.79 | 7 | EN16931_Rechnungskorrektur.pdf
total | none |  | 1021.91 | 2 | zugferd_2p0_EXTENDED_Fremdwaehrung.pdf
total | none |  | 2000.00 | 2 | zugferd_2p0_EN16931_Innergemeinschaftliche_Lieferungen.pdf
total | none |  | 233.47 | 4 | Avoir_FR_type381_BASIC.pdf
total | none |  | 340.96 | 3 | EN16931_ElektronischeAdresse.pdf
total | none |  | 39077.22 | 2 | ZUGFeRD_2.0_fully_compliant_complete.pdf
total | none |  | 518.99 | 1 | zugferd_2p1_EXTENDED_Warenrechnung.pdf
total | none |  | 529.87 | 1 | zugferd_2p0_EN16931_Gutschrift.pdf
total | none |  | 571.04 | 7 | MustangGnuaccountingBeispielRE-20190610_507.pdf
