package Util;

import java.io.File;
import java.io.IOException;
import java.net.URISyntaxException;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;

/**
 * Locates the installation directory (Répertoire d'installation): the folder
 * that holds the Frontend resources (images, Neighbor, fonts).
 *
 * Resolution order: the STRUCTURE_HOME environment variable, then the first
 * ancestor of the Frontend code location that contains "images" and
 * "library/neighbor", then the current working directory.
 */
public final class InstallDir {

	private static File home;
	private static File neighborWorkDir;

	private InstallDir() {
	}

	public static synchronized File home() {
		if (home == null) {
			home = locate();
		}
		return home;
	}

	/** A file inside the installation directory. */
	public static File file(String relativePath) {
		return new File(home(), relativePath);
	}

	/** Path of a file inside the installation directory, as a String. */
	public static String path(String relativePath) {
		return file(relativePath).getPath();
	}

	/**
	 * The STRUCTURE engine: bin/structure in the installation directory, then
	 * "structure" on the PATH. Returns null if neither is executable.
	 */
	public static File engine() {
		File local = file("bin/structure");
		if (local.isFile() && local.canExecute()) {
			return local;
		}
		String pathEnv = System.getenv("PATH");
		if (pathEnv != null) {
			for (String dir : pathEnv.split(File.pathSeparator)) {
				if (dir.isEmpty()) {
					continue;
				}
				File candidate = new File(dir, "structure");
				if (candidate.isFile() && candidate.canExecute()) {
					return candidate;
				}
			}
		}
		return null;
	}

	/** The Neighbor executable shipped in the installation directory. */
	public static File neighbor() {
		return file("library/neighbor/neighbor");
	}

	/**
	 * A writable working directory for Neighbor. Neighbor reads and writes
	 * paths relative to its working directory (library/neighbor/plots/...,
	 * library/neighbor/fontfile), so that layout is recreated in a temporary
	 * folder and the font file copied into it.
	 */
	public static synchronized File neighborWorkDir() throws IOException {
		if (neighborWorkDir == null) {
			File dir = Files.createTempDirectory("structure-neighbor").toFile();
			File plots = new File(dir, "library/neighbor/plots");
			if (!plots.mkdirs()) {
				throw new IOException("Cannot create " + plots);
			}
			Files.copy(file("library/neighbor/fontfile").toPath(),
					new File(dir, "library/neighbor/fontfile").toPath(),
					StandardCopyOption.REPLACE_EXISTING);
			neighborWorkDir = dir;
		}
		return neighborWorkDir;
	}

	/** The folder where Neighbor reads its input and writes its plots. */
	public static File neighborPlotsDir() throws IOException {
		return new File(neighborWorkDir(), "library/neighbor/plots");
	}

	private static File locate() {
		String env = System.getenv("STRUCTURE_HOME");
		if (env != null && !env.isEmpty()) {
			File dir = new File(env);
			if (dir.isDirectory()) {
				return dir.getAbsoluteFile();
			}
			System.err.println("STRUCTURE_HOME is not a directory: " + env);
		}
		try {
			File code = new File(InstallDir.class.getProtectionDomain()
					.getCodeSource().getLocation().toURI());
			for (File dir = code.getAbsoluteFile(); dir != null; dir = dir
					.getParentFile()) {
				if (isInstallDir(dir)) {
					return dir;
				}
			}
		} catch (URISyntaxException | SecurityException
				| NullPointerException e) {
			// fall through to the working directory
		}
		return new File(System.getProperty("user.dir")).getAbsoluteFile();
	}

	private static boolean isInstallDir(File dir) {
		return new File(dir, "images").isDirectory()
				&& new File(dir, "library/neighbor").isDirectory();
	}
}
