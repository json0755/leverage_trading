// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "forge-std/Script.sol";
import "../src/SimpleLeverageDEX.sol";
import "../src/MockUSDC.sol";

contract DeploySimpleScript is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);
        
        // 部署MockUSDC
        MockUSDC usdc = new MockUSDC();
        console.log("MockUSDC deployed at:", address(usdc));
        
        // 部署SimpleLeverageDEX
        // 初始vETH储备: 1000 ETH
        // 初始vUSDC储备: 2,000,000 USDC (价格 = 2000 USDC/ETH)
        uint256 initialVETH = 1000 * 1e18;
        uint256 initialVUSDC = 2000000 * 1e6;
        
        SimpleLeverageDEX dex = new SimpleLeverageDEX(initialVETH, initialVUSDC);
        console.log("SimpleLeverageDEX deployed at:", address(dex));
        
        // 设置USDC地址（需要手动调用或在构造函数中设置）
        console.log("Remember to set USDC address in the DEX contract!");
        console.log("Initial ETH/USDC price:", (initialVUSDC * 1e18) / initialVETH / 1e6);
        
        vm.stopBroadcast();
    }
}