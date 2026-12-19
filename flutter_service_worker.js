'use strict';
const MANIFEST = 'flutter-app-manifest';
const TEMP = 'flutter-temp-cache';
const CACHE_NAME = 'flutter-app-cache';

const RESOURCES = {"index.html": "c5ebba42f096afc49a2a5def99c774a3",
"/": "c5ebba42f096afc49a2a5def99c774a3",
"heroes/gokboru.png": "8fc19140340e1ae3b706216077278003",
"heroes/daghani.png": "4198a3b72e1c718929fba91a576cfb0b",
"heroes/suiyesi.png": "8daef44c9a6f452ef0910c21cb9f0216",
"heroes/semruk.png": "c41c4b4674ee2044fc85a8c32494bf9a",
"heroes/itbarak.png": "7a1fb17d79fe827de6700e10067e89c0",
"heroes/alkarisi.png": "fc5dc0c11b521e14c42905df1d5ecd08",
"heroes/abra.png": "b48fb57ef969f77a6000e696f1947137",
"heroes/tulpar.png": "a75979cabf8f396964a0a8946cd0f9c1",
"heroes/karabasan.png": "19dfc3ec4105da618f36fe1948834339",
"heroes/kayababasi.png": "4198a3b72e1c718929fba91a576cfb0b",
"heroes/hortlak.png": "19dfc3ec4105da618f36fe1948834339",
"heroes/sahmeran.png": "6dd8437077d5f902fba7f170bee7d49f",
"heroes/odana.png": "5e7b1a7f850350d3ed3b33ec36b7451c",
"heroes/tasgolem.png": "85290f0d4abc9903e856a21cc3109c0f",
"heroes/huma.png": "71e1f0f3f2682ec64514d020d405fd87",
"heroes/tepegoz.png": "f42e8bac34c2d7a49af5f68815c2850d",
"heroes/bayanay.png": "c0601b4ba3f53d5a5db090e4a1e19830",
"heroes/arcura.png": "958dffafb38decbf795f5bcd013abcaf",
"heroes/merkut.png": "33c9f74957e9c1b7b9554d06339e1f1d",
"heroes/alazhan.png": "55788dacb7cbefc6e02f63e05ef5c114",
"heroes/sese.png": "8e730494ae30d58d855e0cc5126e6b21",
"heroes/golkarisi.png": "8daef44c9a6f452ef0910c21cb9f0216",
"heroes/yelbegen.png": "18bb570c92202db2b045f56418be66f7",
"heroes/yutpa.png": "4c79ee46ae7674639e46575e642b07ad",
"heroes/kamber.png": "55788dacb7cbefc6e02f63e05ef5c114",
"heroes/magaraiyesi.png": "c0093a9b826af0cbe5e8f1584f285af5",
"heroes/meseiyesi.png": "6dd8437077d5f902fba7f170bee7d49f",
"heroes/umay.png": "e09557f388dc7d9ebbdaea9852e99195",
"heroes/yelana.png": "8e730494ae30d58d855e0cc5126e6b21",
"heroes/yalcuk.png": "81bada20b3afafe0a7a792529e7e2508",
"manifest.json": "b1d1a8eaac7b1bc2c656c9fc3c695b19",
"version.json": "75ce219cce930da751064ba48cabb8d6",
"flutter.js": "888483df48293866f9f41d3d9274a779",
"assets/AssetManifest.bin": "baa9c6390a50ae0bf12206cabfe70ce4",
"assets/fonts/MaterialIcons-Regular.otf": "fb3902db48dde59f608d45167aa25cac",
"assets/NOTICES": "211db3eaeda5ae6c2ef2779ffd0e0fdd",
"assets/AssetManifest.bin.json": "0f500b14a1ba2e9d3d332b476e286776",
"assets/assets/fonts/NotoSansOldTurkic.ttf": "8186bb0f4596bfe331060e46d7b41794",
"assets/assets/fonts/Cinzel.ttf": "1508f55ab758848d97d365c9c7c89bb9",
"assets/assets/fonts/NotoSans.ttf": "6a5147fa312dc4988f1b44dcb61a7c0e",
"assets/assets/fonts/OFL-Cinzel.txt": "6aa143810354691fd0bf485775301a98",
"assets/assets/fonts/OFL-Noto.txt": "ead60c8cdf357c455cf69725c35c3b2d",
"assets/assets/elements/wind.svg": "e0dc018ed4fafb9e5ec80d28b0f58275",
"assets/assets/elements/steppe.svg": "087a9d0a77f476bfd1eb496396d903b7",
"assets/assets/elements/fire.svg": "e763e87407aa57e67f5cc63cef43507a",
"assets/assets/elements/forest.svg": "2f7cd66a5462b1fe5452aab890dcb618",
"assets/assets/elements/water.svg": "444e62c0c776cefd8e8d425fef0d70d1",
"assets/assets/elements/dark.svg": "6b60a5d93b1d3fd256fc33a710bfa2f5",
"assets/assets/story/bg_p1_nehir.jpg": "8b564759281ce30373402508e3afbb6e",
"assets/assets/story/portrait_baba_2.png": "58f82a3dd97986a25bbb990255926f7f",
"assets/assets/story/portrait_cocuk_1.png": "1bec65414a60eab15af5e72496667c50",
"assets/assets/story/portrait_baba_1.png": "fc01dd26c8bf1885567381e4bea04b68",
"assets/assets/story/p1.yaml": "a7831b5ea29bf4a6ffd539fa5a8e5268",
"assets/assets/story/portrait_cocuk_3.png": "5a7219ab3e72ca41eda96d741921c69b",
"assets/assets/story/bg_p1_ocak.jpg": "43d89f2d64b24700e8781315c7379f65",
"assets/assets/story/portrait_cocuk_2.png": "b6c01255de99e7f3d38a0e3b0779de10",
"assets/assets/story/bg_p1_cember.jpg": "e019808ef50e5fd7b0d17d2473e27fdb",
"assets/assets/story/portrait_baba_3.png": "7fd9ab7b4d4d032ca58c6111fae9d37b",
"assets/assets/battle/tulpar_3_a.webp": "172fb083301db0dba3ca9f357eb1e71a",
"assets/assets/battle/merkut_2_b.webp": "ea5897457fe5256ed296dacb36cb9bfb",
"assets/assets/battle/alKarisi_3_b.json": "af535131f59a8d39cae114487dbc96f2",
"assets/assets/battle/itbarak_2_b.json": "9098b37127c771c7bfa4d76ab6fe5ba9",
"assets/assets/battle/bozkurt_2_b.webp": "54176357e3a597deca0a7efc421dcdf6",
"assets/assets/battle/talayHan_2_b.json": "028ed89d9d298237677832bbb44ccb20",
"assets/assets/battle/sahmeran_1_b.webp": "990837c623522bb891103254dbd14de8",
"assets/assets/battle/yelbegen_1_b.webp": "d416b87222b916381fe25ae45102dfcb",
"assets/assets/battle/talayHan_3_b.json": "18fb60807e7a106a71b2dfabb6b4aecb",
"assets/assets/battle/itbarak_2_a.json": "045832a5e1fdad30418c39e6a7d8a08b",
"assets/assets/battle/arcura_3_b.webp": "f62a80d82e3e291f013c20902c286a52",
"assets/assets/battle/huma_1_a.webp": "b7c4fd1a05a6b9319d974746415825b0",
"assets/assets/battle/bozkurt_1_b.json": "c63983a885028a7aa8a684d6c96cd939",
"assets/assets/battle/alKarisi_2_a.json": "dbd4ca4436e2c0ca55ebc667e9a48553",
"assets/assets/battle/alKarisi_1_a.webp": "41988477443b4393fc6dd007c2761d7b",
"assets/assets/battle/dagHani_2_a.webp": "e7062f2986104ba1903b3cb449a59568",
"assets/assets/battle/yelbegen_2_a.webp": "4dda91a4bdd58336a55c591a2f262c29",
"assets/assets/battle/sahmeran_2_a.json": "3b36a045bd2986f647c1b50198b583ed",
"assets/assets/battle/alKarisi_3_a.webp": "9deaa238177f798bae4f69dba1414e90",
"assets/assets/battle/alKarisi_1_a.json": "81a1a56c5228dce2c2127cdb1e8aa371",
"assets/assets/battle/tulpar_2_b.webp": "2024413663518dd12fbdbd08dce89c3c",
"assets/assets/battle/arcura_2_b.json": "7178f79c860fb2a79a98c8ec5028506b",
"assets/assets/battle/sahmeran_2_b.webp": "10ac98a87dccaca7ec459c0840ef2f9b",
"assets/assets/battle/yalcuk_1_b.webp": "b3ce47720478792a3470a135a0cec9a4",
"assets/assets/battle/abra_1_b.json": "d144666e57b0a21cbb2d5d918939568e",
"assets/assets/battle/yelbegen_3_b.json": "2caea8cead57a065617c76da51f5367d",
"assets/assets/battle/kambar_2_b.json": "cbdabc3dec4af514ce5d56641588f4a5",
"assets/assets/battle/bozkurt_2_a.webp": "24445fbf931e37bf6e9482a4f0ee16bf",
"assets/assets/battle/dagHani_3_a.json": "cbebdd5fd1aa60887e7b4229501ddcd1",
"assets/assets/battle/semruk_1_a.json": "ab91a70ac6cc650a71628556e1f5dead",
"assets/assets/battle/tulpar_2_a.webp": "534e6066ba53220c7f284f1d0ccb201e",
"assets/assets/battle/bayanay_1_b.json": "3a46fa2ad8923f0be507bad270bb7712",
"assets/assets/battle/tepegoz_1_a.json": "6cf42d21dd944a0dd990f1beb093ab8a",
"assets/assets/battle/semruk_1_b.json": "2db0ca860d8304854952aee6c9a0b9e2",
"assets/assets/battle/tulpar_1_a.json": "ccf6f2824992bf347cc6e91fb55eeac5",
"assets/assets/battle/yalcuk_2_a.webp": "8744e5d443ba30ff348c37992304e1a8",
"assets/assets/battle/dagHani_1_b.json": "b3502c49a7ae92567922071f3ee8f69e",
"assets/assets/battle/alKarisi_2_b.json": "a1cb70e57f58ab63947ed85cff9f8875",
"assets/assets/battle/yutpa_1_b.json": "84ee664de6ebc74c91cb470aaf6e7cbd",
"assets/assets/battle/yelbegen_2_b.webp": "e578bbb9c3983c4d26f3dedd8c2f894c",
"assets/assets/battle/tepegoz_2_b.webp": "66d112095fd8f0041a29110b7a3b01be",
"assets/assets/battle/semruk_3_b.webp": "da433382fef761d04f10114ec5da4c6f",
"assets/assets/battle/huma_3_b.webp": "513ae8017d4efc17001c714fce6274b4",
"assets/assets/battle/yutpa_3_a.webp": "082890cf0831944c8b0a89e4e9c5bf69",
"assets/assets/battle/merkut_2_a.webp": "725c8fe14e90e996980349b9f865324e",
"assets/assets/battle/bozkurt_3_a.json": "df2a2f85b762be1b6b87cd894a569579",
"assets/assets/battle/merkut_1_a.webp": "49288d20995f049a7809f28ca968aee7",
"assets/assets/battle/sahmeran_1_a.json": "18a01a291fca24235de88b79eed463e6",
"assets/assets/battle/itbarak_3_a.webp": "970683832ff1bd36106a7b448c3d5f37",
"assets/assets/battle/arcura_3_a.webp": "3cb75f5a18e90496d7640f121411a68e",
"assets/assets/battle/alKarisi_2_b.webp": "d069dea098ba133f2772d27b1d15f96f",
"assets/assets/battle/yelbegen_2_b.json": "772332d6f532c3c4d8361c84a2749756",
"assets/assets/battle/bozkurt_3_b.webp": "06818d7241e4d9d788463b5fbee1dbc1",
"assets/assets/battle/yelbegen_1_a.webp": "1a50798ae1f886b3e5bf27438a42f23b",
"assets/assets/battle/huma_1_b.webp": "e6cecf681d60088fbc41c051005e8ec9",
"assets/assets/battle/itbarak_1_b.webp": "7a5240f7f1e697c618d265531200f125",
"assets/assets/battle/huma_3_b.json": "3fb479a4b5d8ab32b76bae6793e07a44",
"assets/assets/battle/abra_3_b.json": "d9c2222678b9dab13f641a85040c44f7",
"assets/assets/battle/itbarak_1_a.webp": "59be4cdeea5465480ef3155c3cea91e3",
"assets/assets/battle/semruk_3_a.webp": "38f23e2497ac90a8b699812b4182d6af",
"assets/assets/battle/itbarak_1_a.json": "0de15f8abe9288c07d8578cdce97ec38",
"assets/assets/battle/arcura_1_a.webp": "a509d63a82f699135da15bf9ad328a4d",
"assets/assets/battle/dagHani_2_b.json": "eb362d863b9b7063d4aa4086f31a1e3a",
"assets/assets/battle/bayanay_2_b.json": "4fb6f4e01632b02a6aae5fadfa731b4f",
"assets/assets/battle/bozkurt_1_a.webp": "09b84849ecf57d0bcf72f8690007c915",
"assets/assets/battle/talayHan_1_a.webp": "3412a63dd707043dc25675c8108f2cc8",
"assets/assets/battle/tepegoz_3_a.json": "dcd75aca347c3f4ce4136c6b1df616f0",
"assets/assets/battle/bayanay_3_b.webp": "394abdd3146d289e77382e12b4f9bb8a",
"assets/assets/battle/kambar_2_a.json": "21aa6c0a697f92568bf9ab757072208c",
"assets/assets/battle/talayHan_1_a.json": "d13551f305e697fb3ab00a616ae47fb3",
"assets/assets/battle/bozkurt_3_a.webp": "e12dc113eca4c7f84d1f2ce02738027a",
"assets/assets/battle/huma_1_a.json": "d8dcc46dc09c2e895b10c1146d1c660b",
"assets/assets/battle/tulpar_2_b.json": "1c997576d822fc077ff1401ae888d0a9",
"assets/assets/battle/abra_1_a.webp": "319768175f16a6566afc7a4aa422d45e",
"assets/assets/battle/alKarisi_1_b.webp": "651af50c2df9960063c7bd50b0d2b83b",
"assets/assets/battle/arcura_2_a.webp": "9d63a14e6f4eade3c74fc3b9a5423366",
"assets/assets/battle/merkut_1_b.json": "47b1e0d818bb7e5f0a45cebbb36a994e",
"assets/assets/battle/merkut_3_b.json": "0098669ea8233611bf89d57d9653fd9f",
"assets/assets/battle/tulpar_3_b.json": "049004ff5ecb56771cc2943db8aa56ce",
"assets/assets/battle/yutpa_1_a.json": "b10ebb46bcde5d16ddb34ae482d438c6",
"assets/assets/battle/yalcuk_2_a.json": "1427080868fcb5b9aa02902cb7cd5223",
"assets/assets/battle/yalcuk_1_a.json": "30a5586c5db54c2e5f9958c2ee24fd1e",
"assets/assets/battle/yalcuk_3_a.json": "8cc4f5dd3b72d03ffe8aee4bf26e5da4",
"assets/assets/battle/itbarak_3_b.json": "eb7d01401878f5b3927c9255a766ca5e",
"assets/assets/battle/bozkurt_2_a.json": "467b8d5487b7abbaee78791e5f75afde",
"assets/assets/battle/yelbegen_1_a.json": "bc120908949b6adf3efb82ab1d371fec",
"assets/assets/battle/itbarak_2_b.webp": "a85f419a7d6be61b0aa52f56ff590995",
"assets/assets/battle/abra_2_b.webp": "5f1e74d503535520307e5640f1e74156",
"assets/assets/battle/huma_1_b.json": "9b4767219336d4166ebf2517711ddc3e",
"assets/assets/battle/bayanay_3_a.json": "95cc436dcd300691259938d8a1ce996b",
"assets/assets/battle/yalcuk_3_b.json": "dddda0a8fb6bdd1c99883d8420171475",
"assets/assets/battle/bayanay_1_a.webp": "f1bc6537fd5197b47f3770ee91ad0f50",
"assets/assets/battle/yelbegen_3_b.webp": "d9a5a461c6e045ade380c4ab834ee933",
"assets/assets/battle/bayanay_2_a.json": "cc70e04ae47b3ea89e2feb85d8fd247e",
"assets/assets/battle/yelbegen_3_a.json": "111c4eee733045ca8506ff5e15780b95",
"assets/assets/battle/huma_3_a.webp": "ab8f83a35fe2a39508e44cb4a21469ee",
"assets/assets/battle/kambar_1_a.webp": "9364f93ff013d3343193f326869e8d46",
"assets/assets/battle/bayanay_3_b.json": "36e7553b907026d6908ab36da1ecfd13",
"assets/assets/battle/yelbegen_3_a.webp": "172be57d4e3477d1681e5f037628705a",
"assets/assets/battle/merkut_2_a.json": "4752ccdbe14d7a5a3bbf286ba08325cf",
"assets/assets/battle/merkut_1_a.json": "5cd0fe2babbf9aea99e3df75922ff9e2",
"assets/assets/battle/talayHan_2_b.webp": "662cb672b629f355d04678751b2dbeb2",
"assets/assets/battle/huma_2_b.json": "b94358c7433c23d38bc308946b65e25e",
"assets/assets/battle/talayHan_3_b.webp": "44b438d6b96e96b6ac8710ffed822946",
"assets/assets/battle/sahmeran_1_b.json": "c64ab5d198e2b2bbb1275f32bc38d612",
"assets/assets/battle/tepegoz_2_a.webp": "4cd3eb96f11ffe7b9b6f0f7fab2300fa",
"assets/assets/battle/talayHan_2_a.webp": "6620751805f0d1aea605b6dcf1a82a2b",
"assets/assets/battle/dagHani_1_b.webp": "6115741ffa68c218651380cb46c0c0d5",
"assets/assets/battle/semruk_2_b.webp": "54bfa7bcd08fdb07abf5aba2b018c45b",
"assets/assets/battle/yutpa_3_a.json": "63c485377370aebecaa55b5340352f1e",
"assets/assets/battle/yalcuk_1_a.webp": "8b86b967e9e018ff83d678f79ec007a7",
"assets/assets/battle/semruk_3_a.json": "86049536e053a25661c94d13e14bff46",
"assets/assets/battle/abra_1_a.json": "618c2df2b8bbbcded83cac9a076b36d6",
"assets/assets/battle/tepegoz_3_a.webp": "4b210e89dbf18437f6041f45a17dc638",
"assets/assets/battle/tepegoz_1_b.json": "b13b357392e2e0d04939da857fedbe7d",
"assets/assets/battle/itbarak_3_b.webp": "6316eca23e9532f350b1e0bb5eb5d89c",
"assets/assets/battle/kambar_2_a.webp": "a6d261b7ca434f910af18b97892663f5",
"assets/assets/battle/tepegoz_1_b.webp": "89be2f9b8a312b72fd499f5e0706aabc",
"assets/assets/battle/arcura_1_b.json": "74214cc8cc4a2fb7211a62fd754f1ec2",
"assets/assets/battle/tepegoz_2_a.json": "47b858cebfb636a02d3ef332c566be5d",
"assets/assets/battle/huma_2_a.webp": "17b61dbfbd658ed152a930616ccbf862",
"assets/assets/battle/abra_2_a.webp": "01d07afcdf8f284c2cbcf8ed586a094b",
"assets/assets/battle/yelbegen_1_b.json": "a9a12859c58d808408ad1aaddf83d665",
"assets/assets/battle/yutpa_1_b.webp": "60b831ff1b228bc774f502b0f1aef83b",
"assets/assets/battle/tulpar_1_a.webp": "a059a7a7498cf4d4a83c8c66fec541b1",
"assets/assets/battle/tepegoz_2_b.json": "2425bdf6e425b0b058006c41b512db79",
"assets/assets/battle/kambar_3_b.webp": "98191f1d63d4bbec75506474f07b58c0",
"assets/assets/battle/talayHan_2_a.json": "586a8156686e68d6e8839e8b2a5d2166",
"assets/assets/battle/yutpa_2_b.json": "327fbdf9d398c24029724b6d2c2b07a5",
"assets/assets/battle/tepegoz_3_b.webp": "83a02e4ce2872f2257a656ed7f609bbd",
"assets/assets/battle/dagHani_2_a.json": "132e25ee8835eed7773684f23c6367b1",
"assets/assets/battle/arcura_2_b.webp": "2adc9f83d8d98dd583bfc2e6dd4db9bf",
"assets/assets/battle/abra_1_b.webp": "47be6c688a04e42afa8bf7960f7170f7",
"assets/assets/battle/tepegoz_3_b.json": "274f4ffadaf90482511f784fb038ec59",
"assets/assets/battle/semruk_2_b.json": "ba777c2c66ad68836fac6a9159b21eae",
"assets/assets/battle/yutpa_2_a.webp": "11716b19fa246eee20ef73c8db0cce5d",
"assets/assets/battle/talayHan_3_a.webp": "fa902d6c9507ffc3456de7938eceea6f",
"assets/assets/battle/arcura_3_a.json": "9061b6896904d91d5df305a57440cc52",
"assets/assets/battle/itbarak_3_a.json": "365966238868bff8aaea03937bd454e0",
"assets/assets/battle/yalcuk_2_b.webp": "889af0e81a0e3a4cb973694ee6e5752c",
"assets/assets/battle/yutpa_2_b.webp": "eba1cca050bca5f4bc87d881724babf0",
"assets/assets/battle/yutpa_2_a.json": "f3fd3b7298175d5233b883fce7de54a9",
"assets/assets/battle/semruk_2_a.json": "8610cf68b39418cd9c6f0c2a48344439",
"assets/assets/battle/bayanay_1_a.json": "9270f3043bb1a830172a5bfaa2e41757",
"assets/assets/battle/semruk_1_a.webp": "ac23804f755056d70976f8e2dcf2a156",
"assets/assets/battle/yalcuk_2_b.json": "1798abbd99d83cd97e8819a8cf7d7e6b",
"assets/assets/battle/tulpar_1_b.json": "b7a6f3308586007e78d3e1f8ec2b5943",
"assets/assets/battle/tepegoz_1_a.webp": "54aa8adce9bf162c1aecc80e072ff780",
"assets/assets/battle/bozkurt_1_a.json": "eabc54ae5c414cbd5543cbcf71a0e692",
"assets/assets/battle/abra_3_a.json": "835344294149e5f19d874d329aa54450",
"assets/assets/battle/tulpar_3_b.webp": "8bcb2098cd363866438d0e4883e5cdf1",
"assets/assets/battle/dagHani_1_a.webp": "87f4acd2d34e60f7d9961e955e58880b",
"assets/assets/battle/semruk_3_b.json": "d271bcf0fa955aa99d29cc50174947f1",
"assets/assets/battle/bozkurt_1_b.webp": "6a71fb386b2032bb36806efe4c744250",
"assets/assets/battle/kambar_2_b.webp": "62b81ea730ce79649f6786e42c735cf5",
"assets/assets/battle/merkut_3_a.webp": "3af89c79df0fc9eba0d62cc5357f80ad",
"assets/assets/battle/tulpar_3_a.json": "d6d0ff8912d3de6810a93cbfabc39064",
"assets/assets/battle/sahmeran_3_a.webp": "66ae76773bf1ef3f9c23f1c52623e452",
"assets/assets/battle/bayanay_3_a.webp": "9c888fb6ddfa8e25474ade939250a7e7",
"assets/assets/battle/arcura_3_b.json": "af0a0b9ad2c11de9787a448c4c5cebbd",
"assets/assets/battle/talayHan_1_b.webp": "8510a5455c86520cfd8acbc81338778e",
"assets/assets/battle/arcura_2_a.json": "1d666cc85537155633b9d61b9667d564",
"assets/assets/battle/kambar_1_b.webp": "494d413a888ad75624f322b8e2d422b6",
"assets/assets/battle/yelbegen_2_a.json": "26f43f616b63e33ba68d676c1703f8b6",
"assets/assets/battle/arena.webp": "f32f4e60b710e46b8a57bd6e17ecc660",
"assets/assets/battle/alKarisi_3_b.webp": "efd7194144314060df458a72c25afff8",
"assets/assets/battle/tulpar_1_b.webp": "4ef99fd3f582f4f0c606ea1110304860",
"assets/assets/battle/kambar_1_b.json": "a986d0328694e422619d557628779846",
"assets/assets/battle/huma_3_a.json": "3bba0076c517805268bb8fd2847fe484",
"assets/assets/battle/yalcuk_1_b.json": "b1b8c28da5b4dce683b1504859d6e8af",
"assets/assets/battle/alKarisi_1_b.json": "65c3afe705475142e5cc42b9fcc89ec1",
"assets/assets/battle/yutpa_3_b.webp": "3b273d0cc34864dfb5f389e04b596f3d",
"assets/assets/battle/bayanay_2_b.webp": "9b330e4cd3e491dbbf4a09ce2d99cfcb",
"assets/assets/battle/sahmeran_3_b.webp": "e7c7075769e2502aa29a9d2fd3d1e2db",
"assets/assets/battle/kambar_3_a.json": "c5ec70d82a864c54ba934acebc7e1d97",
"assets/assets/battle/sahmeran_2_b.json": "fbc67a7893295323a6b7a5c8c0f0173c",
"assets/assets/battle/dagHani_3_b.webp": "3af0a0eb1d3fd9756296fb25ad407511",
"assets/assets/battle/merkut_1_b.webp": "95372271047ee5816b3cbcedfbff347e",
"assets/assets/battle/kambar_3_a.webp": "469a51c1b32d351b3e0776a1a6a8c40e",
"assets/assets/battle/abra_2_a.json": "1772b749ba7d93316f1b628cd01cda3b",
"assets/assets/battle/sahmeran_2_a.webp": "e30e16ba28362e1691d72637591b912d",
"assets/assets/battle/itbarak_1_b.json": "88dd062b956d4627d7d48eba24c86d31",
"assets/assets/battle/huma_2_b.webp": "ce0efb1eed273e9f13acab40d9ffa944",
"assets/assets/battle/sahmeran_3_b.json": "d740410d45db92e96e68621838bb5ee6",
"assets/assets/battle/dagHani_3_b.json": "a52c79f436a9ee8ffe6fed0653cb79d8",
"assets/assets/battle/sahmeran_3_a.json": "11267e87bcfefd9e47c7b90529500f3b",
"assets/assets/battle/talayHan_1_b.json": "5e326b2310b8daf099df401bac8ff940",
"assets/assets/battle/huma_2_a.json": "545ed05c36a24145865cbaa9008f9bd9",
"assets/assets/battle/alKarisi_2_a.webp": "bd1e92ed3ea6da6593bc1dd6f3add0ef",
"assets/assets/battle/abra_3_b.webp": "b5c3163e2b00eda88ec2e57a7e96f976",
"assets/assets/battle/yutpa_3_b.json": "a91b6a1196509c79f314f2f27628dce5",
"assets/assets/battle/yutpa_1_a.webp": "4baeacd584aa2609736ff34c6a09f0f7",
"assets/assets/battle/semruk_1_b.webp": "e421a2a435618383ce950367e0946ed2",
"assets/assets/battle/yalcuk_3_a.webp": "3847b275f5e6ecec45fd2bedff3d8d0c",
"assets/assets/battle/itbarak_2_a.webp": "766913dd674589cd39de8cd69b83e28e",
"assets/assets/battle/abra_3_a.webp": "f28fe7531667bb0f21c0c2629ca0eac0",
"assets/assets/battle/arcura_1_a.json": "de2f2d4d587c9cdb18bda8bf491b46c0",
"assets/assets/battle/semruk_2_a.webp": "47392d8206fa31af46924f6ae3eca9b0",
"assets/assets/battle/abra_2_b.json": "2e856a1854b8f2429c928fcfe2efbaeb",
"assets/assets/battle/dagHani_1_a.json": "14445a86f37afca994c16d3705a20002",
"assets/assets/battle/merkut_3_b.webp": "631c16057e6601e54c818d9b8abdd19f",
"assets/assets/battle/kambar_3_b.json": "91a01d7bcf3c94cd74a059d0033e09ad",
"assets/assets/battle/alKarisi_3_a.json": "97d3815dfddccaee50fd3578378c6436",
"assets/assets/battle/bayanay_2_a.webp": "4099f431da32c6fee8ee94bc8972db3b",
"assets/assets/battle/bayanay_1_b.webp": "47c7ad39125bd35143a19c176f18482e",
"assets/assets/battle/kambar_1_a.json": "55c9aa9157be9fb7985b92ce8af16399",
"assets/assets/battle/talayHan_3_a.json": "915c8e674898ac04f340babb1c492386",
"assets/assets/battle/bozkurt_3_b.json": "23cbfb7089107e4f434cbd9bddaec6b8",
"assets/assets/battle/yalcuk_3_b.webp": "7925224a730c696e505ddf30b76b234c",
"assets/assets/battle/dagHani_2_b.webp": "0d7954b1ceb299c5d44a218d823a92f3",
"assets/assets/battle/bozkurt_2_b.json": "6206b0a06c32cb02dc5b13b6eb58901d",
"assets/assets/battle/merkut_3_a.json": "afaa42d0b24c68fe537fb4f208889530",
"assets/assets/battle/tulpar_2_a.json": "c58e5b8bfd69647130452ee1955700a3",
"assets/assets/battle/sahmeran_1_a.webp": "df612e918c8e016e4ce8ab9764c0bda9",
"assets/assets/battle/arcura_1_b.webp": "c90e6ebfa152204d37e441d2c59919c3",
"assets/assets/battle/dagHani_3_a.webp": "302ee4ce43d41038f96d95bf761f109f",
"assets/assets/battle/merkut_2_b.json": "bb137469968b6113606b9f3a7272f634",
"assets/assets/audio/sfx/saldiri_tas.mp3": "16a552d99fb2df320498aed26faebbee",
"assets/assets/audio/sfx/saldiri_sihir.mp3": "192f5bb47c4cd947f8c89c53acc13d0b",
"assets/assets/audio/sfx/saldiri_isirik.mp3": "e81fa1d9e66a746ecbd1389af701e585",
"assets/assets/audio/sfx/kart_sec.mp3": "5a40c36b37a2411c86edd4101913a540",
"assets/assets/audio/sfx/saldiri_ates.mp3": "e70bf0bb57ca71a220c85f1e22e9da55",
"assets/assets/audio/sfx/darbe.mp3": "78b688ff773e79ca9e1100bff145f9b2",
"assets/assets/audio/sfx/bozkurt_uluma.mp3": "a32bb0ba49a1db69faddfcfefbc397df",
"assets/assets/audio/sfx/saldiri_sopa.mp3": "4e2fe4e79aef41b3118dcf3dce30cb63",
"assets/assets/audio/sfx/bozkurt_hirlama.mp3": "ed09f4b82353342fc4b3b02cd5a55400",
"assets/assets/audio/sfx/toz.mp3": "a4738bebf104f3aafb0347557687ac62",
"assets/assets/audio/sfx/sayfa_gecis.mp3": "d23e46ba9b04b041c3302e2b4d0c2f57",
"assets/assets/audio/sfx/parsomen_ac.mp3": "e8b37abb44854d2e0cdc9e50d3294645",
"assets/assets/audio/sfx/tiklama.mp3": "a6e0f156f4b3757aa895e718c7300b97",
"assets/assets/audio/sfx/uyari.mp3": "bb8971def26adb67992bbd7b28bcb6bc",
"assets/assets/audio/music/menu_ocak.ogg": "16bba32d82c7c70dc4e7b647db535465",
"assets/assets/audio/music/destansi.ogg": "61e251376b60c621c1b3a0e91fb4f281",
"assets/assets/audio/music/kederli.ogg": "8e0374198531fa66bab62155b49d05ca",
"assets/assets/audio/music/ana_menu.ogg": "b879fa41f9f99ba7a4d1b23685da10a1",
"assets/assets/audio/music/gergin.ogg": "4dbc541bc883ec3dd51c3d21ec0a8bef",
"assets/assets/audio/music/menu_gokturk.ogg": "27623e413cd10558b5b90cd1b6f96755",
"assets/assets/audio/music/mutlu.ogg": "49ec7f9426b68027a641050e94f29b49",
"assets/assets/audio/music/sakin.ogg": "dbab585de6ace183a001eddb23af0312",
"assets/assets/audio/music/savas.ogg": "9936e35d765e44962fc788f44a152912",
"assets/assets/audio/music/savas_hazirlik.ogg": "49c77f0074ce326d504dcf2148932232",
"assets/assets/audio/music/gizemli.ogg": "e7aec3f241d08e5218cadafc6c7601b7",
"assets/assets/audio/music/menu_yol.ogg": "fa886819fa49306c65dd35a8db1e6115",
"assets/assets/ui/team_emblem_gok.png": "366ce74dc9e3c536455b8c343b12267c",
"assets/assets/ui/icon_link.png": "cfe90bd76674a01cbc7d10f41ed79f5d",
"assets/assets/ui/icon_battle.png": "1a09ec5b0dc7663634ed36e55b8b343b",
"assets/assets/ui/icon_ore_od.png": "c3a1d22026911c76be628ba13effba5d",
"assets/assets/ui/icon_ore_temur.png": "a75f2b2e29ab5f28fd9dca5c037449c1",
"assets/assets/ui/toz_button_glow.png": "a9991b113a0ff29eeec000dacc7f661b",
"assets/assets/ui/battle_icon_swap.png": "9c34a080c992ec19b148fbe1c660b58d",
"assets/assets/ui/icon_shard.png": "f8a24750fe0cde9f91789a7db0bcfeb3",
"assets/assets/ui/toz_button_locked.png": "3285183d987812a91eb38684783bc364",
"assets/assets/ui/icon_chat.png": "50f20ad09ed4e76d42dba63f89bb3525",
"assets/assets/ui/dialog_box.png": "4348e8a7c445c13d6aab74e7583e55f8",
"assets/assets/ui/card_frame_yer.png": "de78bf87b04e26823535cdaf2ec57ae1",
"assets/assets/ui/icon_edit.png": "95c51702eb1c8bf432145e68e9ec06ea",
"assets/assets/ui/bg_hero_detail.jpg": "c533340f0f22150718b81c0d7292def1",
"assets/assets/ui/bench_slot_normal.png": "35929b1cf9d3357e3769c259a80521d2",
"assets/assets/ui/kut_orb.png": "49770d7326a0e1062767ced66962fd76",
"assets/assets/ui/icon_el_od.png": "fa9401c8ddad32500840dec38e8145ee",
"assets/assets/ui/target_strip.png": "cabd05f7169b2c065e550c5c57d08a5a",
"assets/assets/ui/icon_role_yardimci.png": "87b32cb4860ea1f4e9c9d0f4e9f4384b",
"assets/assets/ui/divider.png": "f9301227bcdcbf944c1a9c1ebe0a2272",
"assets/assets/ui/icon_role_onder.png": "489ef7fbfa71372efe795fcd910cd3f0",
"assets/assets/ui/tab_inactive.png": "4fa7184976c354ccc71009de6a829509",
"assets/assets/ui/icon_ore_toprak.png": "4f68c9aab60b67dfe55578c0c6718be1",
"assets/assets/ui/icon_ore_yel.png": "f9c8f6270a739b16fb0e20875460edf5",
"assets/assets/ui/attack_pressed.png": "408b701033e099525ae718c33b15b38a",
"assets/assets/ui/name_plate.png": "45c68c8e6a1832cc5a5f29bc0e963068",
"assets/assets/ui/icon_el_yel.png": "5eb7ad32446d1989e9d1f4c9ca7dac48",
"assets/assets/ui/bar_housing.png": "491a288977e61e87097ae90805340c56",
"assets/assets/ui/README.md": "7b692e15d755aae5d8410c3247ecaf84",
"assets/assets/ui/star_bronze.png": "8fa6841433fc65e0243580b70ce32db9",
"assets/assets/ui/parchment_close.png": "5ae059bf6097bff06260497c7e3400fb",
"assets/assets/ui/heroes/hero_yutpa_2.webp": "639feeea46772dca3edd9fd3c9a605be",
"assets/assets/ui/heroes/portrait_sahmeran_2.webp": "88c951cd654514c8193ffdf79f684c67",
"assets/assets/ui/heroes/portrait_abra_2.webp": "0cf0237cf6e7c3d58460fe156caad733",
"assets/assets/ui/heroes/portrait_dagHani_3.webp": "94bafbe73441a8e70d5b8f30762f08e4",
"assets/assets/ui/heroes/hero_kambar_3.webp": "8b6e0486e36e5e62bd24c2f4f4eb5c6a",
"assets/assets/ui/heroes/portrait_bayanay_3.webp": "a3833913ed15b629fb4612aa56582d03",
"assets/assets/ui/heroes/portrait_bozkurt_2.webp": "71ee90f25cc6489869be02203f93339d",
"assets/assets/ui/heroes/portrait_tulpar_2.webp": "448bbf3e0ce99276af43b9521524549f",
"assets/assets/ui/heroes/hero_tepegoz_2.webp": "46a294e64d39e75bab92a48f9db55f0d",
"assets/assets/ui/heroes/portrait_itbarak_3.webp": "109cb015f019aff8512b639ed06b64f1",
"assets/assets/ui/heroes/hero_talayHan_3.webp": "5e5b414eb11597d4a7e4afea04464b85",
"assets/assets/ui/heroes/portrait_bozkurt_1.webp": "548f73863a3ddfcb039402e81fc4a558",
"assets/assets/ui/heroes/hero_huma_3.webp": "63c4d7d6d1994f8eb26b542c39622d29",
"assets/assets/ui/heroes/portrait_talayHan_3.webp": "b01d9f82150d91720172ecd339e4e1d8",
"assets/assets/ui/heroes/hero_sahmeran_3.webp": "6bf249613238fb0810536153acbc4c66",
"assets/assets/ui/heroes/hero_bozkurt_1.webp": "86320e71bda1b7a7d2ad06f8c63eee84",
"assets/assets/ui/heroes/portrait_kambar_3.webp": "0992b0402764913e62c04e7f486b5eb8",
"assets/assets/ui/heroes/portrait_huma_2.webp": "d1a9ebbf4296291042c307493af6521a",
"assets/assets/ui/heroes/portrait_semruk_1.webp": "24fb0e48dc5a94be69147bd80c6559f2",
"assets/assets/ui/heroes/hero_alKarisi_2.webp": "0936fb69bb0748410e1ecd1353e36430",
"assets/assets/ui/heroes/hero_tulpar_1.webp": "17818d29a84a2696b2a18a6a9faa8aa2",
"assets/assets/ui/heroes/hero_tulpar_3.webp": "e81604f3b2ccd136021299ee39009c77",
"assets/assets/ui/heroes/portrait_talayHan_2.webp": "21bb4e0b21c913099eee277087644826",
"assets/assets/ui/heroes/hero_abra_2.webp": "8edd05c552a7da04a7dba90c1c1c39d0",
"assets/assets/ui/heroes/portrait_alKarisi_3.webp": "386d13b0af990d9b70b6d516c6120598",
"assets/assets/ui/heroes/portrait_talayHan_1.webp": "d43b929bd046ca14523e1d1c57fd1d58",
"assets/assets/ui/heroes/portrait_yelbegen_1.webp": "e5b200ca44328358cc700bc8e1590522",
"assets/assets/ui/heroes/portrait_merkut_2.webp": "113d053b982928e86e4caedfc84f6abe",
"assets/assets/ui/heroes/portrait_abra_3.webp": "e1c90cc861109fb446a75cbdf919de41",
"assets/assets/ui/heroes/portrait_semruk_3.webp": "4e8db83c91ba7c62eb04f571e643c802",
"assets/assets/ui/heroes/portrait_tepegoz_1.webp": "09798a9ce0201cfc73373271067ce887",
"assets/assets/ui/heroes/hero_bayanay_2.webp": "525ae69b6bcd04453240e8285a092141",
"assets/assets/ui/heroes/portrait_yelbegen_2.webp": "76aea397751250026c28f185689108db",
"assets/assets/ui/heroes/hero_bayanay_1.webp": "797b53e374eb9926f89fa2583660561f",
"assets/assets/ui/heroes/portrait_yutpa_3.webp": "6e3c194abf51921163234977856ff170",
"assets/assets/ui/heroes/hero_arcura_1.webp": "1ea2e9ea233a8d69d9b36e00b3157065",
"assets/assets/ui/heroes/hero_yelbegen_2.webp": "4006dde1cba018c32e565d7f382ca843",
"assets/assets/ui/heroes/portrait_tepegoz_3.webp": "8d0b5d79c975c478026e9cab3121d08f",
"assets/assets/ui/heroes/hero_arcura_2.webp": "9d3e40a09d3c0da9033f3836ef30e982",
"assets/assets/ui/heroes/hero_arcura_3.webp": "303e387569ac7ab552a5576a31c2acb4",
"assets/assets/ui/heroes/hero_abra_1.webp": "18c23460579f49a64f9832ebc6125522",
"assets/assets/ui/heroes/hero_itbarak_3.webp": "3790d0c58aac632fa46d3debaf8be45f",
"assets/assets/ui/heroes/hero_dagHani_3.webp": "59373e7d0038b1883fc7faafa8ff5b10",
"assets/assets/ui/heroes/portrait_bayanay_1.webp": "8a775afcbf16a7da06819b5e1b8a7408",
"assets/assets/ui/heroes/portrait_semruk_2.webp": "93a640e05ad76b29d689263e21c208b8",
"assets/assets/ui/heroes/portrait_huma_3.webp": "f945030e56cc94aa55715fb521a33eb0",
"assets/assets/ui/heroes/portrait_bozkurt_3.webp": "8fee09f05dabb5a017aaae1a5d7e49bb",
"assets/assets/ui/heroes/hero_yutpa_1.webp": "f60d1fdf49ea0b54a0a4853c0d60b7f4",
"assets/assets/ui/heroes/portrait_arcura_2.webp": "5241a04a8b1eda660c8adda9f6fd7c40",
"assets/assets/ui/heroes/portrait_itbarak_1.webp": "cf5b5591d431f66eb9ec1eff968fa479",
"assets/assets/ui/heroes/hero_huma_2.webp": "16490da3a27d87ab2f992c6c14f4e974",
"assets/assets/ui/heroes/portrait_sahmeran_3.webp": "54498dd9c9e7e0d71d872e56e5a96a60",
"assets/assets/ui/heroes/portrait_alKarisi_2.webp": "68bde099c75ec72b66eda951d231a575",
"assets/assets/ui/heroes/portrait_bayanay_2.webp": "b39cdea75292a7fb432288462343b260",
"assets/assets/ui/heroes/portrait_tulpar_1.webp": "cff98300c0c4f7b677f4cd76bd6072a0",
"assets/assets/ui/heroes/hero_itbarak_1.webp": "6197ecd302cd6618bf2c1d7b17e392bf",
"assets/assets/ui/heroes/hero_kambar_2.webp": "912a998055c412ce7c3dc59011f6abbc",
"assets/assets/ui/heroes/portrait_dagHani_2.webp": "d1413ccbcb76d0bb4667c8543ce4cc92",
"assets/assets/ui/heroes/portrait_merkut_3.webp": "a279d4f392e4fd44f48ef2e9984a6199",
"assets/assets/ui/heroes/portrait_yutpa_1.webp": "88be9ca6e02328f03b42b59786935627",
"assets/assets/ui/heroes/hero_bozkurt_2.webp": "8ba7390014945df7e54dcf41ed2f6512",
"assets/assets/ui/heroes/hero_abra_3.webp": "3dcfbe1f9070ca000afb1a9947210471",
"assets/assets/ui/heroes/hero_yalcuk_3.webp": "29300168a2f0ec7d2ff023a5aa7a76c0",
"assets/assets/ui/heroes/hero_semruk_1.webp": "9d09a180cae3fb79bb82b571df70506b",
"assets/assets/ui/heroes/hero_talayHan_1.webp": "25af472d3f086704399ba1290bdb64c2",
"assets/assets/ui/heroes/hero_semruk_3.webp": "5c355201451d22e014062c2f487a1bcc",
"assets/assets/ui/heroes/hero_alKarisi_1.webp": "d0f8e21aa7b9fb3728edd6f4e8e0e69a",
"assets/assets/ui/heroes/portrait_sahmeran_1.webp": "b6fdbdc0d6955c002b0aba23ce112927",
"assets/assets/ui/heroes/hero_yelbegen_3.webp": "57b25917921d089b17c0ffdd799a733d",
"assets/assets/ui/heroes/hero_kambar_1.webp": "701e6a78cb5de5947a800988749b63ef",
"assets/assets/ui/heroes/hero_yutpa_3.webp": "0d5fdb5256cad5fafa694fc8c6ff16ea",
"assets/assets/ui/heroes/hero_talayHan_2.webp": "c440d2b18d60552e8052b75add44c6d1",
"assets/assets/ui/heroes/portrait_tulpar_3.webp": "2af40256129fcafafa962e8726b10743",
"assets/assets/ui/heroes/hero_dagHani_2.webp": "ae7dab9b17ad5582a3b8751d4b284524",
"assets/assets/ui/heroes/hero_merkut_1.webp": "d9fce5762f2f9ba992f800fff86882d3",
"assets/assets/ui/heroes/hero_yelbegen_1.webp": "0002ddbf8ae9de927c10b5a048b941f5",
"assets/assets/ui/heroes/portrait_yutpa_2.webp": "0bce37e460190967f23b6870f9b9c68d",
"assets/assets/ui/heroes/portrait_huma_1.webp": "8aa2f6ac785d2f4c9033978039d9895b",
"assets/assets/ui/heroes/hero_merkut_3.webp": "62ab2cdac2c56a8e7dc1b3279bb674b5",
"assets/assets/ui/heroes/portrait_dagHani_1.webp": "140baffe1a6ab47682e77b15a0a358a0",
"assets/assets/ui/heroes/portrait_itbarak_2.webp": "fadf6e662edaf68367d635609f3bf416",
"assets/assets/ui/heroes/portrait_yalcuk_3.webp": "e717b01431f02db83c3e91668fe6e62b",
"assets/assets/ui/heroes/portrait_kambar_2.webp": "f2f712668a36cf69828dbe6526cbfd18",
"assets/assets/ui/heroes/hero_yalcuk_2.webp": "2d868578b248559ec0d52b8211cac343",
"assets/assets/ui/heroes/hero_huma_1.webp": "718fd0e71661090e23e4a7edde77b5a1",
"assets/assets/ui/heroes/portrait_kambar_1.webp": "3b16c28f14ecd4bbf292cc8aa496af3f",
"assets/assets/ui/heroes/hero_sahmeran_1.webp": "2d6c3fc4efd27dada16da1ce9f0bcced",
"assets/assets/ui/heroes/portrait_arcura_3.webp": "229e134f165eb634794480789f10f7a7",
"assets/assets/ui/heroes/hero_bayanay_3.webp": "7fab211cb45fcefb109d927d9c1ab1d5",
"assets/assets/ui/heroes/portrait_yelbegen_3.webp": "b4e97a62a8e05512b708956de515032c",
"assets/assets/ui/heroes/portrait_arcura_1.webp": "eebdaa032c9ac9bf81a29cb11e243529",
"assets/assets/ui/heroes/portrait_tepegoz_2.webp": "e473e76b1067609e07dcbaba417942b5",
"assets/assets/ui/heroes/portrait_alKarisi_1.webp": "597febee1f04030fb53c8b7a96a48a92",
"assets/assets/ui/heroes/portrait_yalcuk_2.webp": "189c3add80ade11e14ea8ed6386b8d33",
"assets/assets/ui/heroes/hero_merkut_2.webp": "889fafab6a5c7f213b98b885ccd37c7b",
"assets/assets/ui/heroes/portrait_merkut_1.webp": "ad7a6cc60d0e5d8017da23b09823e77e",
"assets/assets/ui/heroes/hero_semruk_2.webp": "64ce7aa345734ebb6cfb898bae762710",
"assets/assets/ui/heroes/hero_alKarisi_3.webp": "27fa1cdc596731d878232bc36b3be0b7",
"assets/assets/ui/heroes/hero_itbarak_2.webp": "3abd47910798391c8cf1321dc48d89d7",
"assets/assets/ui/heroes/hero_dagHani_1.webp": "6d85582376695c72af7d0032e071d01f",
"assets/assets/ui/heroes/portrait_yalcuk_1.webp": "eb3b513436e7e0a5c0da27aee8010478",
"assets/assets/ui/heroes/hero_tepegoz_1.webp": "977c098635fb3c5c2d9301241769ce8d",
"assets/assets/ui/heroes/hero_tepegoz_3.webp": "994f3949a946a07ab78fe19b4a7e84cd",
"assets/assets/ui/heroes/hero_tulpar_2.webp": "a5a29a56faf579e3f12f3378f19a7f9a",
"assets/assets/ui/heroes/hero_sahmeran_2.webp": "b1b8ad87429527bd8e477dcbcad40e82",
"assets/assets/ui/heroes/hero_bozkurt_3.webp": "13a77b15d41ca87b3d898da4ae2a7e8c",
"assets/assets/ui/heroes/portrait_abra_1.webp": "fb4072d1c589dbae4319df5d71696328",
"assets/assets/ui/heroes/hero_yalcuk_1.webp": "368d33bdf4b81cc1085f09e71fe46b27",
"assets/assets/ui/battle_icon_cards.png": "9b69ab04ab3501f9744ae46155d5385e",
"assets/assets/ui/icon_events.png": "9009ea125338dd2c154f7d27f4a34355",
"assets/assets/ui/logo_emblem.png": "2d9c82da918bb1956693ccd9a4d5f8fe",
"assets/assets/ui/stat_row.png": "cc68119c4ef6c52cab4e04a577866fe9",
"assets/assets/ui/miracle_ready.png": "3e5448c8f06b3cded87f991487ae94c6",
"assets/assets/ui/icon_role_kalkan.png": "ce8a0f0a980e280b3644156c3fadfee2",
"assets/assets/ui/icon_heroes.png": "d2ced50f4dfdfba1e9468ffb62237978",
"assets/assets/ui/kilim_strip.png": "da2d09de69ad49af1c30476930bcb1da",
"assets/assets/ui/avatar_frame.png": "9380fa3da860857b2f863f874e3e7390",
"assets/assets/ui/input_field.png": "338a67776b2cb430eb31f60ca7fb9bc8",
"assets/assets/ui/icon_role_vurucu.png": "6812b9d2ba431af743d7cfd0d3c9f82f",
"assets/assets/ui/icon_el_sub.png": "bb2437c23daec9f9eb69d64ece4af3dd",
"assets/assets/ui/bg_hero_detail_yeralti.jpg": "bfc512962e5eed4f99ef95b812daf422",
"assets/assets/ui/card_frame_yeralti.png": "2873d8cad4bd8e2beef8ba8c6b8a4ac9",
"assets/assets/ui/icon_el_agac.png": "0496ef093b86abc0fd7df631fd9a2c33",
"assets/assets/ui/button_primary_pressed.png": "3b5ac7a01cadc546326ecbeb9f6ca6f9",
"assets/assets/ui/icon_language.png": "1cddf1daf37dff19323ed00af12e897f",
"assets/assets/ui/icon_about.png": "1722ee3ce5043f2b9250e9e1df89a04f",
"assets/assets/ui/button_secondary_normal.png": "7b85469f24e50ed315bcee351f9e7556",
"assets/assets/ui/attack_normal.png": "3f3b2aceab67e2ef196d4027467577b2",
"assets/assets/ui/team_emblem_yer.png": "120dd61f1fd4611298bff1b7a4827d84",
"assets/assets/ui/team_emblem_yeralti.png": "1583a694d668a0615cacf373a17f96e0",
"assets/assets/ui/icon_ore_sub.png": "534ec1b480cf4fb835724cf031f27885",
"assets/assets/ui/star_spirit.png": "cbc77d26b6d38249843efcada23cf553",
"assets/assets/ui/icon_paw.png": "73afbdd1ae27b027632db1b78fcdefb8",
"assets/assets/ui/star_gold.png": "f67de8761391d49684d5acbe0b04838e",
"assets/assets/ui/attack_disabled.png": "2b05ccfa10a1755a0f67a8ac72a42151",
"assets/assets/ui/panel.png": "75965291504a5e80bfc0e01f69b67b20",
"assets/assets/ui/toz_socket_locked.png": "b986a81127a57f2647d7ddaa648729e6",
"assets/assets/ui/tab_active.png": "40cda44e61f2f1c2ad99226869643968",
"assets/assets/ui/icon_mail.png": "1fa6061658aa0047df13078b394d40af",
"assets/assets/ui/bench_slot_resting.png": "6d15469ca7c9ea1380e4290924e2316e",
"assets/assets/ui/icon_ore_agac.png": "d8e13b3edaf00d10610ac46c46928c05",
"assets/assets/ui/bench_slot_ready.png": "b7b7177f75358e90bbeb2bd79f503572",
"assets/assets/ui/icon_crystal.png": "d078b694db1e2c981ee03f840420d6b0",
"assets/assets/ui/icon_pvp.png": "69b004d07157cacb182be09eb6e10ee6",
"assets/assets/ui/icon_market.png": "9ce2f4a1a3526e706df9c19200cc66d3",
"assets/assets/ui/icon_sfx.png": "86f86673a930ed877c5b5b487df9d3c0",
"assets/assets/ui/chest_daily.png": "b3e44c3b67ab9b97339095f14c8fdc2c",
"assets/assets/ui/icon_story_progress.png": "9152e80209da4c1eace7eb8c4f2d17e4",
"assets/assets/ui/topbar.png": "2618580074dc504f27ca2ac48e730167",
"assets/assets/ui/timer_ring.png": "7af95cc7110b8953f590238922616ba4",
"assets/assets/ui/map_story.jpg": "5c09f73c5056c1313d8a0d6b0284ea85",
"assets/assets/ui/toz_button_pressed.png": "ffeb420082daf22e0076c7c16fc10558",
"assets/assets/ui/counter_plate_plus.png": "9e65b952d12738636cb1e18e5ec7149f",
"assets/assets/ui/bg_home_s1.jpg": "c6744c28eae821abb4c339e9c14b54d5",
"assets/assets/ui/button_primary_disabled.png": "f467c435c5d4c4a24a6a5d5d4e6ff50e",
"assets/assets/ui/icon_story.png": "14dccd717de472298c1071e6d6722d4c",
"assets/assets/ui/icon_button_normal.png": "1b7219423edb157915ab4e89a63aa54a",
"assets/assets/ui/icon_el_toprak.png": "c13347c7a5f29aa4de0705cff41e154a",
"assets/assets/ui/miracle_charging.png": "0adb1a44ee0c8d85f7f0f7da7b2793cd",
"assets/assets/ui/bottombar.png": "91c835c55ba3d3f4a5c623316a33b162",
"assets/assets/ui/icon_power.png": "3dfe1eca54f6cc61ce6ba5122e580062",
"assets/assets/ui/battle_icon_arena.png": "4c055532aac8f6296deabfa8464e6ba6",
"assets/assets/ui/icon_close.png": "d8121dfc833baa1b61aaf715a58c9eb7",
"assets/assets/ui/bg_profile.jpg": "7e11472193991d20a319402083666995",
"assets/assets/ui/portrait_bozkurt.jpg": "e531310c7433735073b1f0a23d1526a2",
"assets/assets/ui/map_fog.png": "bd8055cd19697268e71977d595310220",
"assets/assets/ui/battle_topbar.png": "5fa1afb23c882cf2b0743c02ead99895",
"assets/assets/ui/battle_icon_retreat.png": "73b76f72159ad4fe65f94e48208a8a9d",
"assets/assets/ui/icon_inventory.png": "39cd1b89d34a4272f7bca5fc29b52cc4",
"assets/assets/ui/icon_el_temur.png": "82404a802077b234ee4095eb9243084f",
"assets/assets/ui/button_primary_normal.png": "bfef782916b6c10417e3557baac512ae",
"assets/assets/ui/ring_target.png": "97a3ef5faf5a39dd8a4f94e42b321040",
"assets/assets/ui/icon_back.png": "1b8ffe4786943d728b6922a380f67a66",
"assets/assets/ui/icon_button_pressed.png": "ed204920ec09c969db4cbf115236a785",
"assets/assets/ui/icon_settings.png": "82ba1cfa68b10f844f6cd5d97d845f47",
"assets/assets/ui/portrait_frame.png": "29765422cfb41081b8aca5b19ea008c7",
"assets/assets/ui/icon_miracles.png": "175c1d9a1ceda410ec736ec1ced352b4",
"assets/assets/ui/icon_friends.png": "973b1aedaeb3f4821cc2230f92738956",
"assets/assets/ui/chest_valuable.png": "1527736fab617715ce643b14b2fa9af5",
"assets/assets/ui/bg_hero_detail_gok.jpg": "3de715059de1460ca53542599633e11b",
"assets/assets/ui/chest_event.png": "d052ed380322677b339c26830afb7dc0",
"assets/assets/ui/icon_akce.png": "1ede32d19e619fab2953536cbe478157",
"assets/assets/ui/toz_button_normal.png": "ae8c67e38481ededad08efda0335dc33",
"assets/assets/ui/badge_plate.png": "c4073be77e2743312a600f85c2080d79",
"assets/assets/ui/icon_training.png": "25732c0e121f057e78a41d6105ec6a3d",
"assets/assets/ui/shard_frame.png": "9fefd6a512e9d27cdaecb4c48d105516",
"assets/assets/ui/card_frame_gok.png": "f0724eca16c06c74ce714be558a3937a",
"assets/assets/ui/icon_music.png": "6636cd07888523be2f6fe61be1ea1087",
"assets/assets/ui/toz_socket.png": "5c58cbe3a870189ebd404f13fa17da48",
"assets/assets/ui/battle_panel.png": "681a0c7da98dcbff966079b634a4eccb",
"assets/assets/ui/battle_icon_log.png": "07fd56cd799fbaa8287c47c8f2498daf",
"assets/assets/ui/ring_select.png": "eefa047e103ef915a63c5b5857075e6d",
"assets/assets/ui/side_button.png": "59e9f6b77058c6075ca18b773defb5f2",
"assets/assets/ui/star_empty.png": "d4bda237d96a2eb3ac6e4982303614a5",
"assets/shaders/ink_sparkle.frag": "ecc85a2e95f5e9f53123dcaf8cb9b6ce",
"assets/packages/cupertino_icons/assets/CupertinoIcons.ttf": "33b7d9392238c04c131b6ce224e13711",
"assets/FontManifest.json": "2869ca3bc457e35e2405855c42e09b21",
"assets/AssetManifest.json": "ab013164d0e29c6b9fc7d80f59555e2c",
"icons/Icon-192.png": "1bc2e3bbe2bf41f118d4fd15b3d38099",
"icons/Icon-512.png": "b59974df2c7a95881cf8769ab3ecc250",
"icons/Icon-maskable-512.png": "f1e9181ebd02cdb69ca3db7294609e90",
"icons/Icon-maskable-192.png": "1b12d27c46d0d4abc9dd4f34f6c20571",
"canvaskit/skwasm.js": "1ef3ea3a0fec4569e5d531da25f34095",
"canvaskit/skwasm_heavy.js": "413f5b2b2d9345f37de148e2544f584f",
"canvaskit/chromium/canvaskit.js": "5e27aae346eee469027c80af0751d53d",
"canvaskit/chromium/canvaskit.js.symbols": "193deaca1a1424049326d4a91ad1d88d",
"canvaskit/chromium/canvaskit.wasm": "24c77e750a7fa6d474198905249ff506",
"canvaskit/skwasm_heavy.js.symbols": "3c01ec03b5de6d62c34e17014d1decd3",
"canvaskit/canvaskit.js": "140ccb7d34d0a55065fbd422b843add6",
"canvaskit/skwasm.js.symbols": "0088242d10d7e7d6d2649d1fe1bda7c1",
"canvaskit/canvaskit.js.symbols": "58832fbed59e00d2190aa295c4d70360",
"canvaskit/skwasm.wasm": "264db41426307cfc7fa44b95a7772109",
"canvaskit/skwasm_heavy.wasm": "8034ad26ba2485dab2fd49bdd786837b",
"canvaskit/canvaskit.wasm": "07b9f5853202304d3b0749d9306573cc",
"favicon.png": "7691e56e025e5e306dc6ce25eddcfc5e",
"flutter_bootstrap.js": "6377fa34f7be86f05956daff8cdb347b",
"main.dart.js": "d2bc00cbaaacb21412570b7e96df6cd8",
"arenas/gok_tengri.jpg": "300b80d02d37acba0e583c30ccec6be3",
"arenas/karanlik_magara.jpg": "32a4a3fb6349754a92e9b2daf15517f4",
"arenas/yeralti.jpg": "5325e3ecf6a9b9c35f43e8064ea3efdb",
"arenas/arena_steppe.jpg": "799f392f8e0bef75381425ec2df91ed9",
"arenas/orman.jpg": "79523082ed3658e3ac23e0e4190f74c3",
"arenas/ergenekon.jpg": "59c26d10145735daab9eab53f842a5eb",
"arenas/tuna.jpg": "a9caa6a6aa2bca20bf0e3fb494161f8e"};
// The application shell files that are downloaded before a service worker can
// start.
const CORE = ["main.dart.js",
"index.html",
"flutter_bootstrap.js",
"assets/AssetManifest.bin.json",
"assets/FontManifest.json"];

// During install, the TEMP cache is populated with the application shell files.
self.addEventListener("install", (event) => {
  self.skipWaiting();
  return event.waitUntil(
    caches.open(TEMP).then((cache) => {
      return cache.addAll(
        CORE.map((value) => new Request(value, {'cache': 'reload'})));
    })
  );
});
// During activate, the cache is populated with the temp files downloaded in
// install. If this service worker is upgrading from one with a saved
// MANIFEST, then use this to retain unchanged resource files.
self.addEventListener("activate", function(event) {
  return event.waitUntil(async function() {
    try {
      var contentCache = await caches.open(CACHE_NAME);
      var tempCache = await caches.open(TEMP);
      var manifestCache = await caches.open(MANIFEST);
      var manifest = await manifestCache.match('manifest');
      // When there is no prior manifest, clear the entire cache.
      if (!manifest) {
        await caches.delete(CACHE_NAME);
        contentCache = await caches.open(CACHE_NAME);
        for (var request of await tempCache.keys()) {
          var response = await tempCache.match(request);
          await contentCache.put(request, response);
        }
        await caches.delete(TEMP);
        // Save the manifest to make future upgrades efficient.
        await manifestCache.put('manifest', new Response(JSON.stringify(RESOURCES)));
        // Claim client to enable caching on first launch
        self.clients.claim();
        return;
      }
      var oldManifest = await manifest.json();
      var origin = self.location.origin;
      for (var request of await contentCache.keys()) {
        var key = request.url.substring(origin.length + 1);
        if (key == "") {
          key = "/";
        }
        // If a resource from the old manifest is not in the new cache, or if
        // the MD5 sum has changed, delete it. Otherwise the resource is left
        // in the cache and can be reused by the new service worker.
        if (!RESOURCES[key] || RESOURCES[key] != oldManifest[key]) {
          await contentCache.delete(request);
        }
      }
      // Populate the cache with the app shell TEMP files, potentially overwriting
      // cache files preserved above.
      for (var request of await tempCache.keys()) {
        var response = await tempCache.match(request);
        await contentCache.put(request, response);
      }
      await caches.delete(TEMP);
      // Save the manifest to make future upgrades efficient.
      await manifestCache.put('manifest', new Response(JSON.stringify(RESOURCES)));
      // Claim client to enable caching on first launch
      self.clients.claim();
      return;
    } catch (err) {
      // On an unhandled exception the state of the cache cannot be guaranteed.
      console.error('Failed to upgrade service worker: ' + err);
      await caches.delete(CACHE_NAME);
      await caches.delete(TEMP);
      await caches.delete(MANIFEST);
    }
  }());
});
// The fetch handler redirects requests for RESOURCE files to the service
// worker cache.
self.addEventListener("fetch", (event) => {
  if (event.request.method !== 'GET') {
    return;
  }
  var origin = self.location.origin;
  var key = event.request.url.substring(origin.length + 1);
  // Redirect URLs to the index.html
  if (key.indexOf('?v=') != -1) {
    key = key.split('?v=')[0];
  }
  if (event.request.url == origin || event.request.url.startsWith(origin + '/#') || key == '') {
    key = '/';
  }
  // If the URL is not the RESOURCE list then return to signal that the
  // browser should take over.
  if (!RESOURCES[key]) {
    return;
  }
  // If the URL is the index.html, perform an online-first request.
  if (key == '/') {
    return onlineFirst(event);
  }
  event.respondWith(caches.open(CACHE_NAME)
    .then((cache) =>  {
      return cache.match(event.request).then((response) => {
        // Either respond with the cached resource, or perform a fetch and
        // lazily populate the cache only if the resource was successfully fetched.
        return response || fetch(event.request).then((response) => {
          if (response && Boolean(response.ok)) {
            cache.put(event.request, response.clone());
          }
          return response;
        });
      })
    })
  );
});
self.addEventListener('message', (event) => {
  // SkipWaiting can be used to immediately activate a waiting service worker.
  // This will also require a page refresh triggered by the main worker.
  if (event.data === 'skipWaiting') {
    self.skipWaiting();
    return;
  }
  if (event.data === 'downloadOffline') {
    downloadOffline();
    return;
  }
});
// Download offline will check the RESOURCES for all files not in the cache
// and populate them.
async function downloadOffline() {
  var resources = [];
  var contentCache = await caches.open(CACHE_NAME);
  var currentContent = {};
  for (var request of await contentCache.keys()) {
    var key = request.url.substring(origin.length + 1);
    if (key == "") {
      key = "/";
    }
    currentContent[key] = true;
  }
  for (var resourceKey of Object.keys(RESOURCES)) {
    if (!currentContent[resourceKey]) {
      resources.push(resourceKey);
    }
  }
  return contentCache.addAll(resources);
}
// Attempt to download the resource online before falling back to
// the offline cache.
function onlineFirst(event) {
  return event.respondWith(
    fetch(event.request).then((response) => {
      return caches.open(CACHE_NAME).then((cache) => {
        cache.put(event.request, response.clone());
        return response;
      });
    }).catch((error) => {
      return caches.open(CACHE_NAME).then((cache) => {
        return cache.match(event.request).then((response) => {
          if (response != null) {
            return response;
          }
          throw error;
        });
      });
    })
  );
}
