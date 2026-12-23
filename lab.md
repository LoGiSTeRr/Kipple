# Lab results, renaming, macOS 26.7.3 (25G342), arm64, 2026-12-23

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

[32/34] Linking tool
[33/34] Applying tool
Build complete! (32.63s)
2026-12-23 23:11:34.483 tool[2339:10799] Drawing a PDFPage when its PDFDocument is nil is unsupported.
IOServiceMatchingfailed for: AppleM2ScalerParavirtDriver
document(1).pdf | Amazon invoice $2,014.00 2014-08-03.pdf | Invoices | ready | invoice 1.00 | Mentions "invoice" and "invoice number"; Found a total; Found who it's from
document(10).pdf | Invoice EUR 49.99 2022-08-09.pdf | Invoices | ready | invoice 0.85 | Mentions "invoice" and "factuur"; Found a total
document(11).pdf | Bank statement 2026-11-01.pdf | Bank statements | ready | bankStatement 1.00 | Mentions "account statement" and "opening balance"
document(12).pdf | Keller medical letter 2026-10-09.pdf | Health | ready | medical 0.85 | Mentions "clinic"; Found who it's from
document(13).pdf | Leeds receipt £33.49.pdf | Receipts | ready | receipt 0.90 | Mentions "receipt"; Found a total; Found who it's from
document(14).pdf | Contract 2026-05-04.pdf | Contracts | ready | contract 1.00 | Mentions "agreement" and "signed by"
document(15).pdf | document(15).pdf | Papers | nameKept | document 0.55 | 
document(16).pdf | Ltd payslip 2026-11-27.pdf | Payslips | ready | payslip 1.00 | Mentions "payslip" and "gross pay"; Found who it's from
document(17).pdf | Leeds ticket 2027-03-12.pdf | Travel | ready | ticket 1.00 | Mentions "e-ticket"; Found who it's from
document(18).pdf | Amazon invoice $4.11 2014-08-03.pdf | Invoices | ready | invoice 1.00 | Mentions "invoice" and "invoice number"; Found a total; Found who it's from
document(19).pdf | ECO medical letter.pdf | Health | ready | medical 0.75 | Mentions "clinic"; Found who it's from
document(2).pdf | United States invoice $279.84 2023-04-04.pdf | Invoices | ready | invoice 1.00 | Mentions "invoice" and "invoice date"; Found a total; Found who it's from
document(20).pdf | document(20).pdf | Papers | nameKept | document 0.55 | 
document(21).pdf | Leeds receipt £33.49 2.pdf | Receipts | ready | receipt 0.90 | Mentions "receipt" and "total paid"; Found a total; Found who it's from
document(22).pdf | Leeds receipt £33.49 3.pdf | Receipts | ready | receipt 0.90 | Mentions "receipt" and "total paid"; Found a total; Found who it's from
document(23).pdf | Leeds receipt.pdf | Receipts | ready | receipt 0.90 | Mentions "receipt" and "total paid"; Found who it's from
document(24).pdf | Treasury tax document.pdf | Taxes | ready | tax 0.90 | Mentions "tax return" and "internal revenue service"; Found who it's from
document(25).pdf | document(25).pdf | in | notSure | document 0.30 | 
document(26).pdf | document(26).pdf | Papers | nameKept | document 0.55 | 
document(3).pdf | Invoice €717.97 2014-04-19.pdf | Invoices | ready | invoice 0.85 | Mentions "factuur"; Found a total
document(4).pdf | Microsoft invoice €4,904.94.pdf | Invoices | ready | invoice 0.75 | Mentions "factuur"; Found a total; Found who it's from
document(5).pdf | document(5).pdf | Invoices | nameKept | invoice 0.90 | Mentions "invoice" and "invoice no"
document(6).pdf | Invoice €29.99 2015-07-02.pdf | Invoices | ready | invoice 0.85 | Mentions "facture"; Found a total
document(7).pdf | Invoice €56.02 2022-11-28.pdf | Invoices | ready | invoice 0.85 | Mentions "facture"; Found a total
document(8).pdf | Room Charges Rs receipt 2017-12-31.pdf | Receipts | ready | receipt 1.00 | Mentions "receipt" and "payment received"; Found who it's from
document(9).pdf | Invoice EUR 34.73 2014-05-07.pdf | Invoices | ready | invoice 1.00 | Mentions "rechnung" and "rechnungsnummer"; Found a total
took 13.2 s for 26 files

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
