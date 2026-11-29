
// SPDX-License-Identifier: MIT

pragma solidity ^0.8.26;

contract auctionContract {

    enum AuctionStatus {
        Active,
        Completed,
        Expired
    }

    uint public item_ID;
    address public Owner;

    constructor() {
        Owner = msg.sender;
    }

    // Holder details
    struct Holder {
        string holderName;
        uint holderNumber;
        string holderMail;
        uint holderBalance;
    }

    mapping(address => Holder) public holder;
    mapping(address => bool) public isHolder;

    // Bidder details
    struct Biders {
        string biderName;
        uint biderNumber;
        string biderMail;
        uint biderBalance;
        string[] itemsBroughtbyBidder;
    }

    mapping(address => Biders) public biders;
    mapping(address => bool) public isBider;

    // Auction details
    struct Auction {
        string auctionItem;
        address auctionHolder;
        uint auctionMinimumBid;
        uint auctionEnd;
    }

    mapping(uint => Auction) public auction;
    mapping(uint => AuctionStatus) public auctionStatus;

    // Auction history
    struct History {
        address sellet_Address;
        address buyer_Address;
        uint sellingPrice;
    }

    mapping(uint => History) public history;

    // Highest bidder
    struct Highest {
        address _bidderAddress;
        uint _bidderAmount;
    }

    mapping(uint => Highest) public highestBidder;

    // Holder registration
    function holderData(
        string memory _name,
        uint __number,
        string memory _email
    ) public {

        require(!isHolder[msg.sender], "You already have account");

        holder[msg.sender].holderName = _name;
        holder[msg.sender].holderNumber = __number;
        holder[msg.sender].holderMail = _email;

        isHolder[msg.sender] = true;
    }

    // Create auction
    function holdAuction(
        string memory _itemName,
        uint _minimumPriceBid,
        uint _auctionEnd
    ) public {

        require(isHolder[msg.sender], "Please open a holder account");
        require(_minimumPriceBid > 0, "Minimum bid must be greater than zero");
        require(_auctionEnd > 0, "Duration must be greater than zero");

        auction[item_ID].auctionItem = _itemName;
        auction[item_ID].auctionHolder = msg.sender;
        auction[item_ID].auctionMinimumBid = _minimumPriceBid;
        auction[item_ID].auctionEnd = _auctionEnd + block.timestamp;

        auctionStatus[item_ID] = AuctionStatus.Active;

        item_ID++;
    }

    // Bidder registration
    function bidderData(
        string memory _name,
        uint _number,
        string memory _mail
    ) public {

        require(!isBider[msg.sender], "You already have account");

        biders[msg.sender].biderName = _name;
        biders[msg.sender].biderNumber = _number;
        biders[msg.sender].biderMail = _mail;

        isBider[msg.sender] = true;
    }

    // Locked amount tracking
    mapping(uint => mapping(address => uint)) public lockedAmount;

    function getTotalLocked(address _bidder)
        public
        view
        returns(uint)
    {
        uint totalLocked = 0;

        for(uint i = 0; i < item_ID; i++) {
            totalLocked += lockedAmount[i][_bidder];
        }

        return totalLocked;
    }

    // Place bid
    function bidderPlace(
        uint _auction_itemID,
        uint _bidAmount
    ) public {

        require(isBider[msg.sender], "Account not registered");
        require(!isHolder[msg.sender], "Holder cannot participate");
        require(_auction_itemID < item_ID, "Auction does not exist");

        require(
            auctionStatus[_auction_itemID] == AuctionStatus.Active,
            "Auction is not active"
        );

        require(
            auction[_auction_itemID].auctionEnd > block.timestamp,
            "Auction ended"
        );

        uint newHighestBid =
            auction[_auction_itemID].auctionMinimumBid;

        require(_bidAmount > newHighestBid, "Bid must be higher");

        address previousBidder =
            highestBidder[_auction_itemID]._bidderAddress;

        uint availableBalance =
            biders[msg.sender].biderBalance
            - getTotalLocked(msg.sender)
            + lockedAmount[_auction_itemID][msg.sender];

        require(
            availableBalance >= _bidAmount,
            "Insufficient available balance"
        );

        // Release previous bidder's locked money
        if(previousBidder != address(0)) {
            lockedAmount[_auction_itemID][previousBidder] = 0;
        }

        // Update highest bid
        auction[_auction_itemID].auctionMinimumBid = _bidAmount;

        highestBidder[_auction_itemID] =
            Highest(msg.sender, _bidAmount);

        // Lock new bidder's money
        lockedAmount[_auction_itemID][msg.sender] = _bidAmount;
    }

    // Settle auction
    function winner(uint _auction_ID) public {

        require(msg.sender == Owner, "You are not the owner");
        require(_auction_ID < item_ID, "Auction does not exist");

        require(
            auctionStatus[_auction_ID] == AuctionStatus.Active,
            "Auction already settled"
        );

        require(
            block.timestamp >= auction[_auction_ID].auctionEnd,
            "Auction is still running"
        );

        address buyer =
            highestBidder[_auction_ID]._bidderAddress;

        uint price =
            highestBidder[_auction_ID]._bidderAmount;

        address seller =
            auction[_auction_ID].auctionHolder;

        require(buyer != address(0), "No bids placed");

        // Mark completed
        auctionStatus[_auction_ID] = AuctionStatus.Completed;

        // Internal balance settlement
        biders[buyer].biderBalance -= price;
        holder[seller].holderBalance += price;

        biders[buyer].itemsBroughtbyBidder.push(
            auction[_auction_ID].auctionItem
        );

        // Store history
        history[_auction_ID] =
            History(seller, buyer, price);

        // Release winning bidder's lock
        lockedAmount[_auction_ID][buyer] = 0;
    }

    // Deposit ETH
    function deposit() public payable {

        require(isBider[msg.sender], "Please register first");
        require(msg.value > 0, "Amount must be greater than zero");

        biders[msg.sender].biderBalance += msg.value;
    }

    // Bidder withdrawal
    function withdrawl(uint _amount) public {

        require(isBider[msg.sender], "Account not registered");
        require(_amount > 0, "Amount must be greater than zero");

        uint availableBalance =
            biders[msg.sender].biderBalance
            - getTotalLocked(msg.sender);

        require(
            _amount <= availableBalance,
            "Insufficient available balance"
        );

        biders[msg.sender].biderBalance -= _amount;

        (bool success,) =
            payable(msg.sender).call{value: _amount}("");

        require(success, "Transfer failed");
    }

    // Holder withdrawal
    function holderWithdraw(uint _amount) public {

        require(isHolder[msg.sender], "You are not the holder");
        require(_amount > 0, "Amount must be greater than zero");

        require(
            holder[msg.sender].holderBalance >= _amount,
            "Insufficient holder balance"
        );

        holder[msg.sender].holderBalance -= _amount;

        (bool success,) =
            payable(msg.sender).call{value: _amount}("");

        require(success, "Transfer failed");
    }

    // Mark an ended auction with no bids as expired
    function expireAuction(uint _auction_ID) public {

        require(_auction_ID < item_ID, "Auction does not exist");

        require(
            auctionStatus[_auction_ID] == AuctionStatus.Active,
            "Auction is not active"
        );

        require(
            block.timestamp >= auction[_auction_ID].auctionEnd,
            "Auction is still running"
        );

        require(
            highestBidder[_auction_ID]._bidderAddress == address(0),
            "Auction has bids"
        );

        auctionStatus[_auction_ID] = AuctionStatus.Expired;
    }
}
