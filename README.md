# Compiling Optional Kernel Modules for Synology
## USB modem QMI/MBIM/AT support modules

------------------

## Using Docker

I am just using docker now which automates all the above. All you have to pass is the platform name, like `apollolake`, `geminilake`, or `epyc7002`.

* mapping a volume like the below will automatically pull the created modules out of the build onto the host for publishing.

| :warning: I strongly advise you DO NOT run this in a container on your NAS as the host. The toolkit specifically advises against that, and I think given what it does with `/proc` it might not be a great idea. |
| --- |

```
docker build -t compile_modules .
docker run --privileged --rm -v ./compiled_modules:/compiled_modules:rw -e PLATFORM=apollolake compile_modules
```

On Apple Silicon or another non-x86 host, force the container architecture so the Synology x86_64 toolchain runs correctly:

```
docker build --platform linux/amd64 -t compile_modules .
docker run --platform linux/amd64 --privileged --rm \
  -v ./compiled_modules:/compiled_modules:rw \
  -v ./downloads:/synology-toolkit/downloads:rw \
  -e PLATFORM=epyc7002 \
  compile_modules
```

The `/synology-toolkit/downloads` volume is optional, but it caches the Synology toolchain and kernel source archives between builds.

This fork builds modules commonly needed for Qualcomm/Quectel USB modems:

* `mii.ko`
* `cdc-wdm.ko`
* `usbnet.ko`
* `cdc_ether.ko`
* `cdc_ncm.ko`
* `cdc_mbim.ko`
* `qmi_wwan.ko`
* `usbserial.ko`
* `usb_wwan.ko`
* `option.ko`
* `qcserial.ko`
* `qcaux.ko`

## Experimental - Legacy builds

I've been attempting to build for older kernels, as yet unsuccessfully, but I leave a trail here lest someone can continue and make it work
I have made a 'legacy' Dockerfile for these older builds, where older compilers and OSes are required nmaybe.

```
docker build -t compile_modules_legacy ./Dockerfile_legacy
docker run --privileged --rm -v ./compiled_modules:/compiled_modules:rw -e PLATFORM=avoton compile_modules_legacy
```

#### Once run for your platform, your modules should be available in the appropriate folders for copying to your Synology. Given the above setup, they're in (for example):
 * `compiled_modules/5.10.55+/epyc7002/qmi_wwan.ko`
 * `compiled_modules/5.10.55+/epyc7002/cdc_mbim.ko`
 * `compiled_modules/5.10.55+/epyc7002/option.ko`

#### If you're on a linux box or have WSL, you can check the details of the mod by running, for example:
 * `sudo modinfo compiled_modules/5.10.55+/epyc7002/qmi_wwan.ko` - The `vermagic` line has to match the kernel version of your NAS precisely (including the `+` suffix):
```
filename:       compiled_modules/5.10.55+/epyc7002/qmi_wwan.ko
license:        GPL
depends:        usbnet
vermagic:       5.10.55+ SMP mod_unload
```

#### You can now copy these files to your NAS.

Copy them into a separate directory so system-provided modules are not overwritten:

```
sudo mkdir -p /lib/modules/qmi-modem
sudo cp *.ko /lib/modules/qmi-modem/
sudo cp -r scripts /lib/modules/qmi-modem/
```

#### Change the permissions and ownership of the new `.ko` files on the NAS:
```
sudo chown root:root /lib/modules/qmi-modem/*.ko
sudo chmod 644 /lib/modules/qmi-modem/*.ko
sudo chmod +x /lib/modules/qmi-modem/scripts/*.sh
```

#### Load the modules one time:
```
sudo MODULE_DIR=/lib/modules/qmi-modem /lib/modules/qmi-modem/scripts/load-qmi-modules.sh
```

#### Assuming you received no errors, validate they're loaded:
```
$ sudo lsmod | grep -E 'qmi|mbim|cdc|usbserial|option|qcserial|wwan|mii'
qmi_wwan               36864  0
cdc_mbim               16384  0
cdc_ncm                28672  1 cdc_mbim
cdc_ether              20480  1 cdc_ncm
usbnet                 36864  4 cdc_mbim,cdc_ncm,qmi_wwan,cdc_ether
mii                    16384  1 usbnet
option                 57344  0
usb_wwan               16384  1 option
usbserial              36864  2 usb_wwan,option
```

Some vendor-specific USB modems do not bind automatically after the modules are loaded. For a Quectel-style device such as `2c7c:0125`, bind the QMI interface to `qmi_wwan` and the serial interfaces to `option`:

```
sudo VID=2c7c PID=0125 QMI_INTERFACE=4 SERIAL_INTERFACES="0 1 2 3" \
  /lib/modules/qmi-modem/scripts/bind-quectel-qmi.sh
```

You should then see devices such as:

```
/dev/cdc-wdm0
/dev/ttyUSB0
/dev/ttyUSB1
wwan0
```

#### If you want to load the libraries on startup, add the `insmod` lines from above to a Scheduled Task, running as `root` on boot, or add to a service that is loading modules on startup.


---


## If you want to modify this...

`entrypoint.sh` is where everything happens. If you include additional files be sure to modify the Dockerfile to copy them into the container on build.
Currently, `entrypoint.sh` reads the `PLATFORM` value that's passed in, and uses that to set up the DSM toolchain which downloads the cross-compiler and sets the environment up for build.

`apply_patches.sh` gets called from `entrypoint.sh` before compilation, in case any modifications are needed to config or source.

Once module compilations are complete, compiled modules are copied out to the `/compiled_modules` folder

So... if you want to make significant changes to this, `entrypoint.sh` is the place to start. 

The way this is set up currently (the way I run it, with `--rm`) the container is stateless so DSM toolchain downloads etc happen anew each time.

Happy tinkering! PRs welcome!

