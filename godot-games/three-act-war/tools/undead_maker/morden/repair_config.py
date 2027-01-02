"""Source-specific bones soldier repair dimensions for repeated builds.
World-unit radii from existing approved concept; no change to source rig/rest/animations.
"""
# Source front image height 808 px. Local transverse exposed shaft estimate:
# upper arm 27 px; forearm ~27 px (diagonal correction); thigh roughly 38 px.
SOURCE_HEIGHT_PX=808
SOURCE_DIAMETER_PX={'upperarm':27,'lowerarm':27,'thigh':38,'neck':50}
LIMB_PROFILE={
 'upperarm':(.043,.033,1.02),
 'lowerarm':(.040,.032,1.06),
 'thigh':(.061,.048,1.00),
 'calf':(.037,.026,.67),
}
# Source V6 radii for explicit comparison only.
LEGACY_PROFILE={'upperarm':(.039,.028,.67),'lowerarm':(.031,.024,.67),'thigh':(.050,.037,.67),'calf':(.037,.026,.67)}
CERVICAL_RADII=[.055,.054,.052,.051,.056,.058,.043]
CERVICAL_LEGACY=[.044,.043,.039,.038,.044,.049,.035]
CERVICAL_RINGS=[(0,1.475,-.028),(0,1.525,-.016),(0,1.565,.002),(0,1.602,.022),(0,1.638,.043),(0,1.675,.063),(0,1.70,.073)]
# Collar top slopes down in front and follows existing neck joint; rear slightly higher.
COLLAR_RINGS=[(1.475,0,.012,.157,.119,0.,0.),(1.508,0,.012,.149,.117,.05,.0),(1.553,0,.017,.108,.087,.31,.005),(1.583,0,.025,.082,.076,.65,.012)]
COLLAR_THICKNESS=.009
SHOULDER_BRIDGE_THICKNESS=.012
SHOULDER_INNER_CROWN=.008

# Bounded source motion sample search (0/.025/.045/.065m); selected both .065m.
# Only medial zone moves, original outer shoulder beyond 70mm remains fixed.
SHOULDER_MEDIAL_SHIFT={'l':.065,'r':.065}
SHOULDER_MEDIAL_FADE=.070

