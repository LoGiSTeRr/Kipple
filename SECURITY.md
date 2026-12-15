# Security

Kipple moves files to the Trash and renames files on people's Macs, so safety reports matter a lot to us.

If you find a way to make Kipple touch something it shouldn't (outside the folders it lists, the Photos library,
Mail, Messages, Keychains, system folders), or a problem with the license server, please email
**hello@kippleclean.app** with the steps to reproduce it. Please don't open a public issue for it first.

We'll answer within a few days, fix it as a priority and credit you in the release notes if you'd like.

How Kipple keeps files safe is described in the README (PathGuard, the Removal Log, History) and in the code:
`KippleCore/Sources/KippleCore/PathGuard.swift`.
