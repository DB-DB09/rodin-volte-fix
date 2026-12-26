import android.os.IBinder;
import android.os.PersistableBundle;
import java.lang.reflect.Method;

/** Usage: CcOverride <slotIndex> key=value [key=value...]   (non-persistent carrier config override) */
public class CcOverride {
    static IBinder svc(String name) throws Exception {
        Class<?> sm = Class.forName("android.os.ServiceManager");
        return (IBinder) sm.getMethod("getService", String.class).invoke(null, name);
    }
    static Object asIface(String stub, IBinder b) throws Exception {
        return Class.forName(stub).getMethod("asInterface", IBinder.class).invoke(null, b);
    }
    static Method find(Object o, String name, int nparams) {
        for (Method m : o.getClass().getMethods())
            if (m.getName().equals(name) && m.getParameterTypes().length == nparams) return m;
        return null;
    }
    public static void main(String[] a) throws Exception {
        int slot = Integer.parseInt(a[0]);
        Object isub = asIface("com.android.internal.telephony.ISub$Stub", svc("isub"));
        Method gs = find(isub, "getSubId", 1);
        Object r = gs.invoke(isub, slot);
        int subId = (r instanceof int[]) ? ((int[]) r)[0] : (Integer) r;
        if (subId < 0) { System.out.println("slot " + slot + ": no active subscription"); System.exit(2); }

        PersistableBundle b = new PersistableBundle();
        for (int i = 1; i < a.length; i++) {
            String[] kv = a[i].split("=", 2);
            if (kv[1].equals("true") || kv[1].equals("false")) b.putBoolean(kv[0], Boolean.parseBoolean(kv[1]));
            else b.putInt(kv[0], Integer.parseInt(kv[1]));
        }
        Object cc = asIface("com.android.internal.telephony.ICarrierConfigLoader$Stub", svc("carrier_config"));
        Method oc = find(cc, "overrideConfig", 3);
        oc.invoke(cc, subId, b, false);
        System.out.println("slot " + slot + " subId " + subId + " override applied: " + b);
    }
}
