"""Source archives and prospective selections. Only held() resolves test records."""
from hashlib import file_digest
from itertools import islice
import io
import zipfile
import numpy as np
from scipy.io import loadmat


FILES = {
    "EMPS": ("EMPS.zip","f0e575c2aba2cb1e236516eefb17674b7e1e4a28de6bfcdc5b5ad68193ef9f59"),
    "Silverbox": ("Silverbox.zip","2398dda503ac4c30f46c7a1ba09d8a8864d001cc71bbeb59f207a054cc592d8c"),
    "BoucWen": ("BoucWenFiles.zip","de16610a9011d1c246690f35eeda0b977e5598d11abb03acfada5c2548433580"),
}
N = 32


def digest(path):
    with path.open("rb") as stream:
        return file_digest(stream,"sha256").hexdigest()


def mat(archive,name,*channels):
    with zipfile.ZipFile(archive) as z, z.open(name) as data:
        values = loadmat(data,variable_names=channels)
    return tuple(np.asarray(values[key],dtype=float).reshape(-1,1) for key in channels)


def silver(archive,record,start,end):
    # Parse only the selected rows by explicit V1/V2 header columns; never read
    # or infer scaling/offset from unselected records or the reserved ramp.
    import csv
    with zipfile.ZipFile(archive) as z, z.open("SilverboxFiles/"+record+".csv") as raw:
        stream = io.TextIOWrapper(raw,encoding="utf-8-sig",newline="")
        reader = csv.reader(stream)
        header = [cell.strip() for cell in next(reader)]
        if "V1" not in header or "V2" not in header:
            raise ValueError("BLOCKED_SILVERBOX_CHANNEL_SCHEMA")
        i_v1, i_v2 = header.index("V1"), header.index("V2")
        rows = list(islice(reader, start, end))
        if len(rows) != end - start:
            raise ValueError("BLOCKED_SILVERBOX_CHANNEL_SCHEMA")
        data = np.array([[float(row[i_v1]), float(row[i_v2])] for row in rows], dtype=float)
    if data.shape != (end - start, 2):
        raise ValueError("BLOCKED_SILVERBOX_CHANNEL_SCHEMA")
    return data[:, :1], data[:, 1:]


def slices(channels,start,end):
    return tuple(x[start:end] for x in channels)


def load(case,directory):
    name,checksum = FILES[case]
    archive = directory/name
    if digest(archive)!=checksum:
        raise ValueError("BLOCKED_EXTERNAL_DATA_SHA256")
    if case=="EMPS":
        channels = mat(archive,"DATA_EMPS.mat","vir","qm")
        train,val = slices(channels,0,17500),slices(channels,18000,24841)
        def held():
            yield "DATA_EMPS_PULSES",True,mat(archive,"DATA_EMPS_PULSES.mat","vir","qm")
        ids = ["DATA_EMPS:0:17500","DATA_EMPS:18000:24841","DATA_EMPS_PULSES"]
    elif case=="Silverbox":
        train = silver(archive,"SNLS80mV",40960,106496)
        val = silver(archive,"SNLS80mV",110592,131072)
        def held():
            yield "Schroeder80mV:10584:11608",True,silver(archive,"Schroeder80mV",10584,11608)
            yield "SNLS80mV:0:40000",False,silver(archive,"SNLS80mV",0,40000)
        ids = ["SNLS80mV:40960:106496","SNLS80mV:110592:131072","Schroeder80mV:10584:11608","SNLS80mV:0:40000"]
    else:
        def channels(signal):
            prefix = "BoucWenFiles/Test signals/Validation signals/"
            return tuple(mat(archive,prefix+c+"val_"+signal+".mat",c+"val_"+signal)[0] for c in ("u","y"))
        multi = channels("multisine")
        n = len(multi[0])
        train,val = slices(multi,0,7*n//10),slices(multi,3*n//4,n)
        def held():
            yield "sinesweep",True,channels("sinesweep")
        ids = [f"multisine:0:{7*n//10}",f"multisine:{3*n//4}:{n}","sinesweep"]
    for x,y in (train,val):
        if x.shape!=y.shape or x.shape[1]!=1 or len(x)<N+512 or not (np.isfinite(x).all() and np.isfinite(y).all()):
            raise ValueError("BLOCKED_EXTERNAL_DATA_SCHEMA")
    return train,val,ids,held
