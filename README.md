# MUHLUK GALLERY

A separate, Vercel-ready gallery site for MUHLUK Official, connected to the existing MUHLUK Digital Solutions Supabase project.

## Included
- Luxury black-and-gold responsive public gallery
- Search and category filtering
- Design detail modal and quotation hand-off link
- Owner admin sign-in using existing Supabase Auth
- Admin check through the existing `public.is_site_admin()` RPC
- Upload originals to a private bucket and watermarked JPEG previews to a public bucket
- Draft/publish/unpublish/delete controls and category creation
- Additive SQL for `gallery_*` tables and two new storage buckets

## Supabase project configuration
The browser client is configured with:
- Project URL: `https://dbmoqlmgwnnimrkykhpo.supabase.co`
- Publishable key: supplied by the project owner; it is designed for browser use.

Never place the Supabase service-role key in this project or in browser code.

## Setup (do these in order)
1. In the existing Supabase project, open SQL Editor.
2. Review `database/01-gallery-additive-setup.sql`. Confirm `public.is_site_admin()` exists and returns a boolean for the current signed-in owner. Then run this gallery-only SQL.
3. Confirm the new `gallery-originals` bucket is private and `gallery-previews` is public. The SQL adds policies that restrict writes to `public.is_site_admin()`.
4. Deploy this folder as a new Vercel project. Do not replace the existing MUHLUK Digital Solutions project.
5. Test public browsing while signed out.
6. Sign in to `/` and open Admin. Test with the existing owner account.
7. Upload a test image, confirm its public preview visibly contains both watermark labels, publish it, and test the quotation link.

## Important integration note
The “Get Something Like This” link opens the current MUHLUK Digital Solutions site with these query parameters:
`source=gallery`, `design_id`, `design_title`, and `design_slug`.

The existing customer enquiry form must be updated to read these parameters and attach the selected design to the enquiry. This package does not modify the existing business site or its enquiry API. Until that integration is added and tested, the link opens the business website but the selected design may not automatically appear in the enquiry.

## Watermark and original-file handling
The current first build generates a watermarked JPEG preview in the administrator's browser before uploading it. The original file is uploaded separately to the private bucket. The public gallery only reads `preview_url`; it never displays the original path.

For stronger production assurance, a later server-side image-processing endpoint should generate previews and validate image content rather than relying on browser-side processing alone.

## Not yet completed / not claimed
- No live Supabase SQL has been run by this package.
- No GitHub repository has been created or modified.
- No Vercel deployment has been performed.
- No live account, storage-policy, or end-to-end quotation test has been performed.
- Existing business enquiry-form integration still needs to be added and tested.
