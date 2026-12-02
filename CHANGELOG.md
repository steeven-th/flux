# Changelog

## [0.7.0](https://github.com/steeven-th/flux/compare/v0.6.0...v0.7.0) (2026-11-30)


### New

* **sidebar:** group tabs by dragging one right below another ([b0513aa](https://github.com/steeven-th/flux/commit/b0513aabdc99667721d5fdad2d372dc4ff55675a))
* **sidebar:** rename a tab, which keeps its name when the page's title changes ([9a3bc81](https://github.com/steeven-th/flux/commit/9a3bc81194d0b0e41342cc1bc3b7ea6e34f89ebe))
* **sidebar:** share a folder or a space by a link, and copy a folder's links ([7c312ea](https://github.com/steeven-th/flux/commit/7c312eab4668ce9334e7bb6d98e827618aa967af))
* **spaces:** export spaces to a file and add them back ([bb68e4a](https://github.com/steeven-th/flux/commit/bb68e4afe4521d23aa6f161e8cf2422284410466))
* **spaces:** swipe two fingers over the sidebar to move between spaces ([9c8e85b](https://github.com/steeven-th/flux/commit/9c8e85be7a83ebf49dddb0a91cf18af5d110fc01))


### Fixed

* **window:** keep clicks at the top of a page from moving or zooming the window ([81bf836](https://github.com/steeven-th/flux/commit/81bf836bbfcfcd00784aa72caa9e5411cd6c7665))

## [0.6.0](https://github.com/steeven-th/flux/compare/v0.5.1...v0.6.0) (2026-11-20)


### New

* **import:** bring each Arc space's whole look ([8189429](https://github.com/steeven-th/flux/commit/81894299dfc3c3ac305d9df35b5211c12e8ddac5))
* **sidebar:** ask whether a folder's tabs go with it ([a43aa87](https://github.com/steeven-th/flux/commit/a43aa877687ac16c78a98ce133bb48aefa49791f))
* **sidebar:** fill live folders from a feed or a GitHub search ([11ffce6](https://github.com/steeven-th/flux/commit/11ffce6785df5f29c5f0d9a695e335864a4512a6))
* **sidebar:** preview pinned tabs, and a calendar's next meeting ([b46628d](https://github.com/steeven-th/flux/commit/b46628da63a1e0bfd5e1d028eb47658a66e4a8d8))
* **sidebar:** show the selected tab and page loading in the space's color ([14408a6](https://github.com/steeven-th/flux/commit/14408a67d80a560c8bff86f9993afc03a8eec130))
* **spaces:** blend a space's colors in a gradient ([f78bee5](https://github.com/steeven-th/flux/commit/f78bee5a4b7f92f0d69661fa075e3fa667ba3bc0))
* **spaces:** choose a space's appearance, grain and SF Symbol icon ([3fe93fe](https://github.com/steeven-th/flux/commit/3fe93fe34c3433ff052ec2a758eaf2911830126f))
* **spaces:** customize a space's color and tint, with a live preview ([ee80b6b](https://github.com/steeven-th/flux/commit/ee80b6b53332dfdc6d4c64700bfafc423d14f48b))
* **welcome:** offer to make Flux yours on first launch ([55c144b](https://github.com/steeven-th/flux/commit/55c144bc789712753c2f6b90b6c4f6b87f28b0fd))
* **window:** place the sidebar, size tabs and tiles, and show pages edge to edge ([c8f32c9](https://github.com/steeven-th/flux/commit/c8f32c96fe9f781daa9e6f583efccc4fd7ebac86))


### Fixed

* **command-bar:** go to an address typed in full before anything else ([963a369](https://github.com/steeven-th/flux/commit/963a369939361cd80e621437ed681f8fe3171ded))
* **sidebar:** clear a tab's hover when the sidebar scrolls under the mouse ([bd54503](https://github.com/steeven-th/flux/commit/bd545037c49eefbe75989fd64e846ed3a5d30b9d))

## [0.5.1](https://github.com/steeven-th/flux/compare/v0.5.0...v0.5.1) (2026-11-19)


### Fixed

* **engine:** print with the system dialog when a page calls window.print() ([08de4fb](https://github.com/steeven-th/flux/commit/08de4fbea48327f5e73c0c2ab62a637918cf9f69))

## [0.5.0](https://github.com/steeven-th/flux/compare/v0.4.0...v0.5.0) (2026-11-18)


### New

* **boosts:** zap elements and add a style sheet and a script to a site ([3f9e3e3](https://github.com/steeven-th/flux/commit/3f9e3e3152647cd0d82f9a161e0674a3653bc9c1))
* **command-bar:** run menu actions and tab actions by name ([bb4056b](https://github.com/steeven-th/flux/commit/bb4056b27ef10115dc00e2c869fa56e914ebf9ef))
* **content-blocking:** block ads and trackers ([17f4dc5](https://github.com/steeven-th/flux/commit/17f4dc50320ef5438383d0799789986c7dffd4f3))
* **content-blocking:** hide the ads filter lists name with CSS ([31bbfc6](https://github.com/steeven-th/flux/commit/31bbfc6a1897bd551710d17f63a2cae23302ee95))
* **content-blocking:** show how many requests were blocked on the page ([3225be4](https://github.com/steeven-th/flux/commit/3225be414953ca13c97acf4163535d3ca589e87c))
* **engine:** block content with the subresource filter on every site ([12ba05c](https://github.com/steeven-th/flux/commit/12ba05cc317da001e91701f069c88bc18ccd6dfa))
* **engine:** count the requests content blocking stops on a page ([bf94e8b](https://github.com/steeven-th/flux/commit/bf94e8b90cc7f114ea6e181b4bf49eb90ea00a70))
* **sidebar:** show pinned tiles in every space ([f9a1e52](https://github.com/steeven-th/flux/commit/f9a1e527021bc8a91ce5f05bcf0c3089cf533a46))
* **sidebar:** show spaces as dots, between arrows or on rows when they don't fit ([009f307](https://github.com/steeven-th/flux/commit/009f307ffab1f881c28cf050badddbb9d75a6589))


### Fixed

* **address:** show the address a page ends on after a redirect ([51f6ef4](https://github.com/steeven-th/flux/commit/51f6ef43b77679c47d0038e3c28554c61f1a6547))
* **sidebar:** keep pinned tiles within the sidebar, and show where tabs pin ([e790fe7](https://github.com/steeven-th/flux/commit/e790fe7edaaea0261c7e1c2cae871b3305dff7f7))

## [0.4.0](https://github.com/steeven-th/flux/compare/v0.3.0...v0.4.0) (2026-11-17)


### New

* **developer-mode:** turn it on by itself for sites served from this Mac ([87cce5f](https://github.com/steeven-th/flux/commit/87cce5fe82ed050308d201e09183586aafa89fe4))
* **engine:** name the helper processes for Flux ([4da8b3e](https://github.com/steeven-th/flux/commit/4da8b3ec7019d5965a7c2d45582a970a78d8dc98))
* **links:** copy page addresses without their tracking parameters ([9d7c0d8](https://github.com/steeven-th/flux/commit/9d7c0d86fe81b064ae85051b6ef0586f43996924))
* **page-menu:** clear the site's cache without signing out ([57a0d68](https://github.com/steeven-th/flux/commit/57a0d6866ddba492f1dcb47fcb50db0cc983bf43))
* **tabs:** ⌃⇥ goes back to the tab used last ([c1680e5](https://github.com/steeven-th/flux/commit/c1680e5dcc003abe2cc9abeee067b839de87de79))
* **tabs:** open a link out of its tab's group, and take tabs out of groups ([e3f7766](https://github.com/steeven-th/flux/commit/e3f77665d0a9f55de26fbc2e9b003cbd27e16590))


### Fixed

* **engine:** keep crash reports with Flux's own data ([4da8b3e](https://github.com/steeven-th/flux/commit/4da8b3ec7019d5965a7c2d45582a970a78d8dc98))
* **engine:** open another app after the user allows it ([4da8b3e](https://github.com/steeven-th/flux/commit/4da8b3ec7019d5965a7c2d45582a970a78d8dc98))
* **peek:** follow the window's appearance in the Peek's background ([2360a20](https://github.com/steeven-th/flux/commit/2360a205c20454ead839bcbe6180c85373da3e6a))
* **tabs:** keep tabs playing sound awake ([f91e71f](https://github.com/steeven-th/flux/commit/f91e71f4319001eedab57ea48e8c092e53e3d919))


### Smaller

* **sidebar:** even spacing in groups and below New Tab ([89da3f4](https://github.com/steeven-th/flux/commit/89da3f44c211fc7ca272cdc7a58ebd4dbc8bb9a5))

## [0.3.0](https://github.com/steeven-th/flux/compare/v0.2.1...v0.3.0) (2026-11-16)


### New

* **page-menu:** choose when a tab sleeps and change the site's zoom ([3762008](https://github.com/steeven-th/flux/commit/376200855ca8284bf9ba37db2687980bbd38893f))
* **page-menu:** set a site's permissions, clear its data and show its certificate again ([fcd10a1](https://github.com/steeven-th/flux/commit/fcd10a12c28bcfefc7bd660e05baee54c1566b2e))
* **page:** offer to save the addresses, cards and IBANs a form held ([60acfe6](https://github.com/steeven-th/flux/commit/60acfe6a452b1f40276f75f89a918e9728175286))
* **page:** pick the Bluetooth, USB, HID or serial device a site asks for ([60acfe6](https://github.com/steeven-th/flux/commit/60acfe6a452b1f40276f75f89a918e9728175286))
* **page:** play videos full screen ([60acfe6](https://github.com/steeven-th/flux/commit/60acfe6a452b1f40276f75f89a918e9728175286))
* **page:** share the screen or a window ([60acfe6](https://github.com/steeven-th/flux/commit/60acfe6a452b1f40276f75f89a918e9728175286))
* **page:** show where the link under the pointer leads ([60acfe6](https://github.com/steeven-th/flux/commit/60acfe6a452b1f40276f75f89a918e9728175286))
* **page:** sign in to sites that ask for a username and a password ([60acfe6](https://github.com/steeven-th/flux/commit/60acfe6a452b1f40276f75f89a918e9728175286))


### Fixed

* **devtools:** open the list of hidden panels and the context menus ([3a5c7c2](https://github.com/steeven-th/flux/commit/3a5c7c25ff8fdfa1d4c53987648d9a78705f90c1))
* **engine:** stop crashing when a form with an address is sent ([6730d50](https://github.com/steeven-th/flux/commit/6730d50e38a0e7e5b69909bb5f66e61cfd5ec496))
* **page:** let sites use the camera and the microphone ([60acfe6](https://github.com/steeven-th/flux/commit/60acfe6a452b1f40276f75f89a918e9728175286))
* **shortcuts:** zoom in with ⌘+ on every keyboard ([d5fa13f](https://github.com/steeven-th/flux/commit/d5fa13f2a87a67d2251bdb5554e6332db33ceaeb))

## [0.2.1](https://github.com/steeven-th/flux/compare/v0.2.0...v0.2.1) (2026-11-16)


### Fixed

* **peek:** open links with a target in a Peek again ([30eeb3e](https://github.com/steeven-th/flux/commit/30eeb3e29570020f91a7f8e43aa44238e55869b6))

## [0.2.0](https://github.com/steeven-th/flux/compare/v0.1.0...v0.2.0) (2026-11-15)


### New

* **spaces:** show which spaces share a profile, and share one from New Space ([95ba611](https://github.com/steeven-th/flux/commit/95ba611f5cb98fff16653c58ab49070a34e542d6))

## 0.1.0 (2026-11-14)


### New

* add a space bar to create, edit, delete and switch spaces ([d488f08](https://github.com/steeven-th/flux/commit/d488f08ecd7edef9b4508d67b86c19fcafcaf7e8))
* add CEF integration, Xcode project and a first two-space prototype ([b2ac06f](https://github.com/steeven-th/flux/commit/b2ac06fa3db4ef44f44d5e3b46a889de61653937))
* **brand:** add the app icon and brand colors ([77731ef](https://github.com/steeven-th/flux/commit/77731ef9aa1c8e3ba58a6adf1bc4d1cf0e033ee7))
* **command-bar:** show addresses, merge duplicates, offer the site of a typed domain first and keep the search ([295e867](https://github.com/steeven-th/flux/commit/295e86731376153dbd6f17efd155b424228efab6))
* **devtools:** choose and add devices for the responsive mode ([30bb93f](https://github.com/steeven-th/flux/commit/30bb93f9bab7299dfce9df627a70bc299bc1c3a1))
* **devtools:** developer mode bar and DevTools docked next to the page ([ade700a](https://github.com/steeven-th/flux/commit/ade700a6204da4dcd9050d3138dd310ec010f723))
* **devtools:** media query bars in responsive mode ([a1521b4](https://github.com/steeven-th/flux/commit/a1521b41cc78e45ef552d72faaefbd66f14a9684))
* **devtools:** open DevTools, the console and the element picker from the keyboard ([917ec54](https://github.com/steeven-th/flux/commit/917ec549580e28e6258c2e47b2617edb1a9056e6))
* **devtools:** responsive mode with a device toolbar above the page ([df211b7](https://github.com/steeven-th/flux/commit/df211b70fd711ba2230e036d0ed2dceeb5dd3d32))
* **engine:** run Flux on EngineCore instead of CEF ([4882ee6](https://github.com/steeven-th/flux/commit/4882ee61007f742c8126715d1e53d8a3b802855b))
* **extensions:** install an extension in other spaces ([da1bce6](https://github.com/steeven-th/flux/commit/da1bce652b3bd971db5dd993eccede186fd1b4ad))
* **extensions:** run toolbar actions and size popups like Chrome ([445aa03](https://github.com/steeven-th/flux/commit/445aa035e3fd8ddbd641cdcab5d644bad73213b9))
* **extensions:** show extension side panels next to the page ([1efac1b](https://github.com/steeven-th/flux/commit/1efac1bebb48770208820eae8f4228c78a9a5527))
* **extensions:** use Chromium's pinned extensions ([e95f60a](https://github.com/steeven-th/flux/commit/e95f60a0c6ab8f67c2d3676c4a875229612c5567))
* **find:** find text in the page with ⌘F ([f9d88cb](https://github.com/steeven-th/flux/commit/f9d88cbe21c549e2e08ce6649d52460e41a6ca83))
* **history:** suggest history pages in the command bar ([e6773b8](https://github.com/steeven-th/flux/commit/e6773b8d7496c00955ce8639c001922cfe888d9c))
* **i18n:** translate Flux into French and choose its language ([667981e](https://github.com/steeven-th/flux/commit/667981e5530543b6990c026a8d2ee87f57d25e8d))
* **import:** import bookmarks, history and site icons from Firefox ([6be6ac5](https://github.com/steeven-th/flux/commit/6be6ac59330971a5b82e89c69956608b4cfb41b4))
* **import:** import from Chrome, Brave and Edge ([07be240](https://github.com/steeven-th/flux/commit/07be240828afe079cb361f645c02a185c2cf39c0))
* **import:** import from Dia, through a common import for every browser ([5316d37](https://github.com/steeven-th/flux/commit/5316d3787f09a47c1744e890bec560e0d1d53d32))
* **import:** import spaces, tabs, passwords and sign-ins from Arc ([11837b2](https://github.com/steeven-th/flux/commit/11837b2647d8a626f275195ebbcebb021fbdba20))
* install extensions from the Chrome Web Store in each space ([ddab383](https://github.com/steeven-th/flux/commit/ddab383107fe5959209aa1bd6906d45698c517ed))
* **library:** downloads and screenshots at the bottom of the sidebar ([3fe079b](https://github.com/steeven-th/flux/commit/3fe079babf7f89b1d5d4ea3b8bfa7afbdb2a8721))
* **library:** show files other apps put in the Downloads folder ([0437d96](https://github.com/steeven-th/flux/commit/0437d96a407dc5fc4dc2cdd3cf43b70ac12610d0))
* **links:** open links from other apps in a little window ([6e7f093](https://github.com/steeven-th/flux/commit/6e7f0931aebef5943cad75b1c079a07f6cb2d076))
* **links:** route links from other apps with rules ([61db054](https://github.com/steeven-th/flux/commit/61db05469e3c58b1941bfbb7ad11863404aa50a0))
* manage extensions in a tab and follow extension changes live ([ddf70bf](https://github.com/steeven-th/flux/commit/ddf70bf7d310bd35c5ecd2dfe20c4a0637261022))
* **media:** control what a hidden tab plays from a mini player ([ddb1252](https://github.com/steeven-th/flux/commit/ddb1252c3ce6862191a24f8404c9f078b57a3222))
* **media:** move a playing video to picture-in-picture when its tab is left ([8d37b14](https://github.com/steeven-th/flux/commit/8d37b147a06d627bdc83b8a306a13104efae7a00))
* **media:** stack the mini players of several tabs and spread them on hover, as in Arc ([67f482d](https://github.com/steeven-th/flux/commit/67f482dc55cbd1937107e8421c6b275f9b5e0864))
* **menus:** add the standard macOS app, Window and Help menus ([726157b](https://github.com/steeven-th/flux/commit/726157bb78d585f23bda5549a46170f2085d31c6))
* **menus:** fill in the About panel and the Help menu ([7839fdd](https://github.com/steeven-th/flux/commit/7839fdd58f5b5471e39126c727d93984c97a4a43))
* **navigation:** command bar for new tabs, open location and tab switching ([bc4f166](https://github.com/steeven-th/flux/commit/bc4f1662be821865bde47cfd070522508652fd94))
* **navigation:** keep Back and Forward after a restart or a tab's sleep ([7d9b0a6](https://github.com/steeven-th/flux/commit/7d9b0a6d947d153820eecd9260eb123e64c666e4))
* **onboarding:** welcome window for the first launch ([a58c727](https://github.com/steeven-th/flux/commit/a58c7277d06567d7680e6458428449a9ef493d86))
* open the emoji picker from the space editor ([e115c4a](https://github.com/steeven-th/flux/commit/e115c4a4c8f8541b1457fe36e98ef1defb4edba1))
* **page:** print, save, stop and view the source of pages ([ee2ae63](https://github.com/steeven-th/flux/commit/ee2ae63649521c3221d12c5db509b69dde395937))
* **passwords:** choose password managers per profile ([8d8e8f3](https://github.com/steeven-th/flux/commit/8d8e8f3f2824d02b4e380c0bfcfa54c1a7e010f1))
* **passwords:** open the space's password manager in a tab ([1293acf](https://github.com/steeven-th/flux/commit/1293acf1ae6c0210837213f471e34c4812039b98))
* **peek:** open links in a Peek over the page ([db992e9](https://github.com/steeven-th/flux/commit/db992e9c1ced8eb44e71c87e57a40fa9d3efd589))
* pinned tabs, folders and drag and drop in the sidebar ([9ac94eb](https://github.com/steeven-th/flux/commit/9ac94ebaed4853fb6ae7553441efcba111deda61))
* pinned tiles and favorites tree with live drag and drop ([6c88974](https://github.com/steeven-th/flux/commit/6c88974fcc58fe28420fdb5ee3dc5360e94b9daa))
* save spaces and tabs in SQLite and restore them at launch ([60fbe58](https://github.com/steeven-th/flux/commit/60fbe58f28423015616961b2e5498c5d81ba2a73))
* **session:** restore the window and where pages were scrolled ([62456b4](https://github.com/steeven-th/flux/commit/62456b411215d69d2e6490200cd197e932c57dd1))
* **settings:** settings window with general and profile settings ([5a08392](https://github.com/steeven-th/flux/commit/5a083926c20d7448a2e68fa64355f491ee031ced))
* **shortcuts:** change keyboard shortcuts in the settings ([361f95e](https://github.com/steeven-th/flux/commit/361f95ed66813406d152ae447d5c963d0095e572))
* show pages as Chrome tabs in borderless windows over the page area ([548b966](https://github.com/steeven-th/flux/commit/548b966979449493ab69e1d5bbf437621cdacb3a))
* show the space's extensions in the sidebar ([cb1782e](https://github.com/steeven-th/flux/commit/cb1782ed6b04e5db15daccc829182fc9e72895aa))
* **sidebar:** collapse, reveal on hover and resize the sidebar ([a3e5e29](https://github.com/steeven-th/flux/commit/a3e5e29333a2c04fe1a9a331f394020758cb8082))
* **sidebar:** collapsible sections, new tab row, space name and dividers ([be23fbc](https://github.com/steeven-th/flux/commit/be23fbc952c8da2e4188072cdc12952d8708c214))
* **sidebar:** duplicate a tab from its context menu, right below it ([dcbda16](https://github.com/steeven-th/flux/commit/dcbda1649859db50eafe366e75c1d1a26303c8c6))
* **sidebar:** group the tabs opened from a tab of Today below it, like Dia ([dcb8453](https://github.com/steeven-th/flux/commit/dcb84537aa1e123b6d203052199f3359c14990d8))
* **split:** drag a tab from the sidebar onto the pages ([89defe5](https://github.com/steeven-th/flux/commit/89defe5b541c064f221eb391a21c81cd79bff721))
* **split:** split view with a bar and DevTools per pane ([10d3d3c](https://github.com/steeven-th/flux/commit/10d3d3c70477146cc912a79eae08a19e80c99a46))
* **tabs:** archive today's tabs after a delay, unload before closing ([b849b44](https://github.com/steeven-th/flux/commit/b849b44c91fec81575a52033ff19f56454236d99))
* **tabs:** open new-tab links in Flux tabs and close tabs with a middle click ([51edd66](https://github.com/steeven-th/flux/commit/51edd6623e290e8ccc0ba4d5c52854418c7a2b3f))
* **tabs:** put inactive tabs to sleep ([b814253](https://github.com/steeven-th/flux/commit/b8142535189268595ef3d95709c2524cf5f3361e))
* **tabs:** switch, duplicate, mute and reopen tabs from the keyboard ([fece879](https://github.com/steeven-th/flux/commit/fece8795ba174d7f7f8677b0eb71a8784a199b83))
* **toolbar:** sidebar header, address bar actions and page options ([56495f8](https://github.com/steeven-th/flux/commit/56495f89a0d3cb52c2b67837729dbb547955ad71))
* **translation:** pages are translated into the profile's first language ([a5cee87](https://github.com/steeven-th/flux/commit/a5cee8753d44aef0f1c6a410b5ccbd9b5b792e79))
* **translation:** translate pages with the user's DeepL or Google key ([1b56492](https://github.com/steeven-th/flux/commit/1b5649215a6ed69d37f343a01d4d3ff334677bbd))
* **translation:** translate the selected text from the context menu ([3f4ff1f](https://github.com/steeven-th/flux/commit/3f4ff1fe1894e04d6f14c62b2db37560d3ee8498))
* **updates:** check for and install updates with Sparkle ([27f77de](https://github.com/steeven-th/flux/commit/27f77de874cf650456b4c467689ba082b3dd95ae))
* **windows:** browse privately in windows that keep everything in memory ([e931c6e](https://github.com/steeven-th/flux/commit/e931c6e4c89cc1a9dd3e22bbdc6e589d73e2c983))
* **windows:** drag a tab to another window ([f3fb7aa](https://github.com/steeven-th/flux/commit/f3fb7aa18ec96b3c41f4aea05efafbcf3b175a90))
* **windows:** open several browser windows, each on a space of its own ([c71199a](https://github.com/steeven-th/flux/commit/c71199a549dc65b66b6dc060de1fe963f51d9a2b))
* **zoom:** zoom pages with ⌘=, ⌘− and ⌘0 ([42a6e0d](https://github.com/steeven-th/flux/commit/42a6e0dca432afe56ead77ede28e471ff971ebb7))


### Faster

* load a space's profile only when it is first needed ([83b92c4](https://github.com/steeven-th/flux/commit/83b92c4bc63b543a50d1c0bdb9bd9043b9435cf0))


### Fixed

* ⌘W closes the settings window instead of the selected tab ([3f22e68](https://github.com/steeven-th/flux/commit/3f22e68fd4250bf71493bb3e3fb78fd02592607e))
* declare why Flux asks for the camera, microphone, location and Bluetooth ([66cd214](https://github.com/steeven-th/flux/commit/66cd214fbcc7cad0d2d03cc3daa271bce9c1a15a))
* **devtools:** open the asked panel and the element picker when DevTools first open ([9a85017](https://github.com/steeven-th/flux/commit/9a85017b854db80ba01e52e690e64efc7e60fd30))
* **downloads:** close the empty tab left by a download ([4e2e2b9](https://github.com/steeven-th/flux/commit/4e2e2b9db12d9d8f7287ead6a894bfe5c8dd83b9))
* **downloads:** keep a page open until its downloads end, and cancel or remove files from the latest ones ([5655341](https://github.com/steeven-th/flux/commit/5655341ec0663f937f9cb74138539ea5bdc6497b))
* **engine:** build with Widevine so protected videos play ([f140168](https://github.com/steeven-th/flux/commit/f140168c7cfa4fee6ca4b781fa948ee8b4e3bc73))
* **engine:** declare DevToolsToggleAction as the struct it is ([99c2e27](https://github.com/steeven-th/flux/commit/99c2e27bd25c268d94a2ad04d36f740df250a8a6))
* **engine:** name the encryption key's keychain item for Flux ([a20f4cc](https://github.com/steeven-th/flux/commit/a20f4ccae9797d6ce3d46897c4fd392a32fb8f25))
* keep focus, clicks and Cmd+Q working with pages in their own windows ([32c2022](https://github.com/steeven-th/flux/commit/32c2022f8249d1765aef63a6e71a68ff89570f24))
* keep the link between a page and the popup it opens ([7a0d96d](https://github.com/steeven-th/flux/commit/7a0d96d6960107291ef35c5461130fbf4258dd62))
* keep the page with Flux's window under tiling window managers ([70fbb2d](https://github.com/steeven-th/flux/commit/70fbb2d89788746c35fe0fb43f4319a297620f74))
* **media:** grow the mini player over the tabs and show its title once it has room ([6cbe004](https://github.com/steeven-th/flux/commit/6cbe004837bf9669bd00a63360e2badf939638fb))
* **media:** keep muted media, short sounds and calls out of the mini player ([4584e7f](https://github.com/steeven-th/flux/commit/4584e7f4f238547cdae323722032d094537f5e29))
* **media:** keep the page shown until its video is in picture-in-picture, so muted Twitch streams keep playing ([091011a](https://github.com/steeven-th/flux/commit/091011a20242b7d93b194a72134429a95af85ddd))
* **media:** move muted streams to picture-in-picture, but not decorative videos ([9781021](https://github.com/steeven-th/flux/commit/97810218c3a83853a0d4cb080cb79136d0db8d39))
* **media:** tell a page with its video in picture-in-picture that it is visible, so streams keep their quality ([9095d2a](https://github.com/steeven-th/flux/commit/9095d2ad3804bde2a7300fe9bc2d2460027089ee))
* **permissions:** ask for site permissions in Flux instead of Chromium's prompt ([6cc4b4d](https://github.com/steeven-th/flux/commit/6cc4b4d3f2d9b0c4f3dd889902f336ae3c79df69))
* **private:** hide the extensions section in private windows ([2ecb117](https://github.com/steeven-th/flux/commit/2ecb11753a7f65361eef84439a0e6f54d4268598))
* quit even when a browser Chromium opened by itself never closes ([ea84f33](https://github.com/steeven-th/flux/commit/ea84f336862e152459d827a3dc25721726e00d26))
* **settings:** title the settings window after the pane shown ([5d4d652](https://github.com/steeven-th/flux/commit/5d4d652a7465474432494fa3374cd8b9971a259e))
* **sidebar:** open folders and sections with one click on their title ([ed6834d](https://github.com/steeven-th/flux/commit/ed6834d0d2e420d14d106e9b43b2cca01bc750cf))
* **sidebar:** open new tabs at the top of Today ([284f849](https://github.com/steeven-th/flux/commit/284f849b64828a6fcfd8c04abe1460ec4b8bd373))
* **sidebar:** reveal the selected tab when it sits in closed folders ([b9a1482](https://github.com/steeven-th/flux/commit/b9a148208c5bdfd47dce87bb167e578f01f9c5e8))
* **sidebar:** show the latest files right above the space bar and push the player up ([6641db6](https://github.com/steeven-th/flux/commit/6641db622bf2aa237a37103287f3ba35dd4eb072))
* **sidebar:** space icons scroll when they don't fit ([fa359e2](https://github.com/steeven-th/flux/commit/fa359e2e7918386b7219fa88ccb2c0c4e2f326ef))
* **toolbar:** edit the address in place in the developer bar ([a9acf55](https://github.com/steeven-th/flux/commit/a9acf554b02f6e3209961b0a85c5470a7ea9bc1f))
* **windows:** stop two windows without a selection from showing the same tab ([f170378](https://github.com/steeven-th/flux/commit/f1703788e6d0335027624f6bcb31ed6da16dcd96))
* **window:** the sidebar no longer sets the window's height ([9935f58](https://github.com/steeven-th/flux/commit/9935f5865c206433ff302796e538431474b66332))


### Smaller

* **devtools:** drop Flux's responsive mode for Chrome's device mode ([049e379](https://github.com/steeven-th/flux/commit/049e37974d892e7c8e2051084e45e7a1ac9f86e7))
* **extensions:** split toolbar actions into a connection, tab lookup and popup watcher ([bef3314](https://github.com/steeven-th/flux/commit/bef3314ac9d41d14fda2c2616512e5094e4d18fc))
* **sidebar:** show the speaker before the title and a background under the mouse ([ee3a8e3](https://github.com/steeven-th/flux/commit/ee3a8e3652f6d684dba62e82d6e6634f233e239b))
