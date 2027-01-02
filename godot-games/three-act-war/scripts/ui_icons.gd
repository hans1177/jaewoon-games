# Original compact pictograms. Shared across every supported locale.
extends RefCounted

const PATHS := {
	"controls":"<path d='M5 3v18M12 3v18M19 3v18'/><circle cx='5' cy='8' r='2' fill='#22354a'/><circle cx='12' cy='15' r='2' fill='#22354a'/><circle cx='19' cy='10' r='2' fill='#22354a'/>",
	"power":"<path d='M13 2 5 13h6l-1 9 9-12h-6z'/>",
	"troops":"<circle cx='12' cy='6' r='3'/><circle cx='5' cy='9' r='2'/><circle cx='19' cy='9' r='2'/><path d='M7 21v-5a5 5 0 0 1 10 0v5M2 20v-4a4 4 0 0 1 4-4M22 20v-4a4 4 0 0 0-4-4'/>",
	"heart":"<path d='M12 21 3.4 12a5.5 5.5 0 0 1 8.6-6.7A5.5 5.5 0 0 1 20.6 12z'/>",
	"attack":"<path d='m4 20 4-4m-1-4 5 5m-2-3 9-11 2 0 0 2-11 9M4 17l3 3'/>",
	"range":"<circle cx='12' cy='12' r='8'/><circle cx='12' cy='12' r='3'/><path d='M12 1v4m0 14v4M1 12h4m14 0h4'/>",
	"clock":"<circle cx='12' cy='12' r='9'/><path d='M12 6v6l4 3'/>",
	"pause":"<rect x='5' y='4' width='5' height='16' rx='1'/><rect x='14' y='4' width='5' height='16' rx='1'/>",
	"play":"<path d='m7 4 13 8L7 20z'/>",
	"speed":"<path d='m3 5 8 7-8 7zm10 0 8 7-8 7z'/>",
	"zoom":"<circle cx='10' cy='10' r='6'/><path d='m15 15 6 6M10 7v6M7 10h6'/>",
	"overview":"<path d='M8 3H3v5m13-5h5v5M3 16v5h5m13-5v5h-5'/><rect x='8' y='8' width='8' height='8' rx='1'/>",
	"deck":"<rect x='3' y='5' width='12' height='16' rx='2'/><path d='M7 2h12a2 2 0 0 1 2 2v14M7 9h4m-4 4h4'/>",
	"enemy":"<rect x='3' y='5' width='12' height='16' rx='2'/><path d='M7 2h12a2 2 0 0 1 2 2v14m-5-8-6 6m0-6 6 6'/>",
	"book":"<path d='M12 5Q7 1 2 4v15q6-3 10 1 4-4 10-1V4q-5-3-10 1v15M5 8l4 1m6 0 4-1'/>",
	"flag":"<path d='M5 22V2m0 1q6-4 10 0l5 1v11q-5-2-9-1t-6 1'/>",
	"home":"<path d='m2 11 10-9 10 9M5 10v11h14V10m-10 11v-7h6v7'/>",
	"back":"<path d='m10 4-8 8 8 8M2 12h20'/>",
	"swap":"<path d='M3 7h18m-4-4 4 4-4 4M21 17H3m4-4-4 4 4 4'/>",
	"retry":"<path d='M3 10a9 9 0 1 1 1 7M3 4v6h6'/>",
	"lock":"<rect x='5' y='10' width='14' height='11' rx='2'/><path d='M8 10V6a4 4 0 1 1 8 0v4m-4 4v3'/>",
	"shield":"<path d='M12 2 3 6v6c0 5 5 8 9 10 4-2 9-5 9-10V6zM12 6v12'/>",
	"spell":"<path d='m12 2 2.8 7.2L22 12l-7.2 2.8L12 22l-2.8-7.2L2 12l7.2-2.8z'/>",
	"cost":"<path d='m12 2 9 5v10l-9 5-9-5V7zM3 7l9 5 9-5M12 12v10'/>",
}
static var cache: Dictionary={}
static func icon(key:String)->Texture2D:
	if not PATHS.has(key):return null
	if cache.has(key):return cache[key]
	var svg:String="<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' width='24' height='24'><g fill='none' stroke='#f5e8c8' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'>"+PATHS[key]+"</g></svg>"
	var im:=Image.new()
	if im.load_svg_from_string(svg,2.0)!=OK:return null
	var tx:=ImageTexture.create_from_image(im)
	cache[key]=tx
	return tx
