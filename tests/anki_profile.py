# What Anki needs to start without asking for a language, and without looking for updates in the net: python3 anki_profile.py FOLDER, which becomes its -b.
import pickle, sqlite3, sys, time

now = int(time.time())
both = {"_global": {"ver": 0, "updates": False, "created": now, "id": 1, "lastMsg": 0, "suppressUpdate": True, "firstRun": False, "defaultLang": "en_US"},
        "User 1": {"mainWindowGeom": None, "mainWindowState": None, "numBackups": 0, "lastOptimize": now, "searchHistory": [], "syncKey": None, "syncMedia": False, "autoSync": False,
                   "allowHTML": False, "importMode": 1, "lastColour": "#00f", "stripHTML": True, "deleteMedia": False}}
store = sqlite3.connect(sys.argv[1] + "/prefs21.db")
store.execute("create table profiles (name text primary key, data blob not null)")
for name, said in both.items():
    store.execute("insert into profiles values (?, ?)", (name, pickle.dumps(said, protocol=4)))
store.commit()
