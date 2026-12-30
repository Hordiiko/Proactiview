package pl.proactivelive.app;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.KeyStore;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

final class ApiKeyStore {
    private static final String PROVIDER = "AndroidKeyStore";
    private static final String CIPHER = "AES/GCM/NoPadding";
    private final String alias;
    private final String valueField;
    private final String ivField;

    private final SharedPreferences preferences;

    ApiKeyStore(Context context) {
        this(context, false);
    }

    ApiKeyStore(Context context, boolean openAi) {
        this(context, openAi ? "openai" : "gemini");
    }

    ApiKeyStore(Context context, String provider) {
        preferences = context.getSharedPreferences("private_settings", Context.MODE_PRIVATE);
        alias = provider + "_api_key";
        String prefix = provider.equals("gemini") ? "" : provider + "_";
        valueField = prefix + "ciphertext";
        ivField = prefix + "iv";
    }

    SharedPreferences preferences() {
        return preferences;
    }

    boolean hasKey() {
        return preferences.contains(valueField);
    }

    String read() throws GeneralSecurityException, IOException {
        if (!hasKey()) return null;
        KeyStore store = loadKeyStore();
        SecretKey key = (SecretKey) store.getKey(alias, null);
        if (key == null) throw new GeneralSecurityException("Key unavailable");
        Cipher cipher = Cipher.getInstance(CIPHER);
        cipher.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(128,
                Base64.decode(preferences.getString(ivField, ""), Base64.DEFAULT)));
        byte[] plain = cipher.doFinal(
                Base64.decode(preferences.getString(valueField, ""), Base64.DEFAULT));
        return new String(plain, StandardCharsets.UTF_8);
    }

    void update(SharedPreferences.Editor editor, String value) throws GeneralSecurityException, IOException {
        if (value.isEmpty()) {
            editor.remove(ivField).remove(valueField);
            return;
        }
        KeyStore store = loadKeyStore();
        SecretKey key = (SecretKey) store.getKey(alias, null);
        Cipher cipher = Cipher.getInstance(CIPHER);
        if (key == null) {
            key = generateKey();
        }
        try {
            cipher.init(Cipher.ENCRYPT_MODE, key);
        } catch (java.security.InvalidKeyException error) {
            store.deleteEntry(alias);
            cipher.init(Cipher.ENCRYPT_MODE, generateKey());
        }
        byte[] encrypted = cipher.doFinal(value.getBytes(StandardCharsets.UTF_8));
        editor.putString(ivField, Base64.encodeToString(cipher.getIV(), Base64.NO_WRAP))
                .putString(valueField, Base64.encodeToString(encrypted, Base64.NO_WRAP));
    }

    private KeyStore loadKeyStore() throws GeneralSecurityException, IOException {
        KeyStore store = KeyStore.getInstance(PROVIDER);
        store.load(null);
        return store;
    }

    private SecretKey generateKey() throws GeneralSecurityException {
        KeyGenerator generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER);
        generator.init(new KeyGenParameterSpec.Builder(alias,
                KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .build());
        return generator.generateKey();
    }
}
