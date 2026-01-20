# Vagrantfile
Vagrant.configure("2") do |config|
  # === Config ===
  box_name = ENV['VAGRANT_BOX_NAME'] || "dummy"
  smb_user = "vagrant-smb"
  smb_pass = ENV['VAGRANT_SMB_PASS']
  
  # Получаем имя свитча из переменной окружения (которую задал run-pipeline.ps1)
  hyperv_switch = ENV['VAGRANT_HYPERV_SWITCH']

  config.vm.box = box_name
  config.vm.box_url = "file://./boxes/#{box_name}.box"

  config.vm.communicator = "winrm"
  config.winrm.username = "vagrant"
  config.winrm.password = "vagrant"
  config.winrm.retry_limit = 30
  
  # === Provider: Hyper-V ===
  config.vm.provider "hyperv" do |h|
    h.vmname = "GhostTask_#{box_name}"
    h.enable_checkpoints = false
    h.memory = 6144
    h.cpus = 4
    h.linked_clone = true 
    
    # ВАЖНО: Мы убрали отсюда ошибочную строку h.virtual_switch_name
  end

  # === Network Configuration ===
  # Вот правильный способ задать свитч в Hyper-V через Vagrant
  if hyperv_switch
    # Если свитч передан - используем его (bridge указывает на имя свитча)
    config.vm.network "public_network", bridge: hyperv_switch
  else
    # Если переменной нет - Vagrant спросит сам (стандартное поведение)
    config.vm.network "public_network"
  end

  # === Shared Folders ===
  config.vm.synced_folder ".", "/vagrant", 
    type: "smb", 
    smb_username: smb_user, 
    smb_password: smb_pass,
    mount_options: ["vers=3.0"]
end