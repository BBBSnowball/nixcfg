Run in a test VM:
```
nix run .#sonline0-initrd-run-qemu --override-input private path:../hosts/sonline0/private/private -L
```

Run in a test VM, with Nix in the initrd:
```
nix run .#sonline0-initrd-run-qemu-install --override-input private path:../hosts/sonline0/private/private -L
```

- Quit the VM: `ctrl+a a x` (omit one "a" if not in screen/tmux)
- SSH into the VM: `ssh root@localhost -p 5555`
- Load non-emergency system config again: `systemctl start initrd.target`

