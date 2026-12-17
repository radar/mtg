# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::DeckValidator do
  def record(name, type, colors, text = "")
    { "name" => name, "type_line" => type, "color_identity" => colors, "oracle_text" => text,
      "legalities" => { "standard" => "legal", "commander" => "legal" } }
  end

  let(:forest) { record("Forest", "Basic Land — Forest", ["G"]) }
  let(:island) { record("Island", "Basic Land — Island", []) }
  let(:leader) { record("Leader", "Legendary Creature — Elf", ["G"], "Partner") }
  let(:other) { record("Other", "Legendary Creature — Human", ["U"], "Partner") }
  let(:bear) { record("Bear", "Creature — Bear", ["G"]) }
  let(:validator) { described_class.new([forest, island, leader, other, bear]) }

  it "counts sideboard copies and exempts basic lands" do
    deck = ["Forest"] * 56 + ["Bear"] * 4
    expect(validator.errors(format: :standard, deck:, sideboard: ["Forest"] * 15)).to be_empty
    expect(validator.errors(format: :standard, deck:, sideboard: ["Bear"])).to include("Too many copies of Bear")
    expect(validator.errors(format: :standard, deck: deck.drop(1), sideboard: ["Forest"] * 16).size).to eq(2)
  end

  it "applies printed copy limits and snapshot legality" do
    bear["oracle_text"] = "A deck can have up to seven cards named Bear."
    bear["legalities"]["commander"] = "banned"
    expect(validator.errors(format: :standard, deck: ["Bear"] * 7 + ["Forest"] * 53)).to be_empty
    expect(validator.errors(format: :commander, deck: ["Leader", "Bear"] + ["Forest"] * 98,
      commanders: ["Leader"])).to include("Bear is not legal in commander")
  end

  it "checks singleton, commander eligibility, basic land mana, size and sideboards" do
    errors = validator.errors(format: :commander, deck: %w[Bear Bear Island], commanders: ["Bear"], sideboard: ["Forest"])
    expect(errors).to include("Invalid commander designation", "Too many copies of Bear",
      "Island is outside commander color identity", "Expected 100 cards including commanders", "Commander has no sideboard")
  end

  it "counts interchangeable names together" do
    v = described_class.new([forest, bear], interchangeable_names: { "Other Bear" => "Bear" })
    deck = ["Forest"] * 55 + ["Bear"] * 4 + ["Other Bear"]
    expect(v.errors(format: :standard, deck:)).to include("Too many copies of Bear")
  end

  it "requires the chosen color before checking color identity" do
    leader["oracle_text"] = "If Leader is your commander, choose a color before the game begins."
    deck = %w[Leader Island] + ["Forest"] * 98
    expect(validator.errors(format: :commander, deck:, commanders: ["Leader"])).to include("Choose a color for Leader")
    expect(validator.errors(format: :commander, deck:, commanders: ["Leader"], chosen_colors: { "Leader" => :blue })).to be_empty
  end

  it "combines partner identities and counts both commanders" do
    expect(validator.errors(format: :commander, deck: %w[Leader Other Island] + ["Forest"] * 97,
      commanders: %w[Leader Other])).to be_empty
  end

  it "rejects mismatched partner abilities" do
    other["oracle_text"] = "Friends forever"
    expect(validator.errors(format: :commander, deck: %w[Leader Other] + ["Forest"] * 98,
      commanders: %w[Leader Other])).to include("Invalid commander designation")
  end

  it "uses the registered Oracle identity even when it differs from printed mana symbols" do
    game = Magic::Game.new(format: :commander)
    players = Array.new(2) { Magic::Player.new }
    game.add_players(*players)
    players.each do |player|
      leader = Magic::Cards::LathrilBladeOfTheElves.new(game:, owner: player)
      player.add_commander(leader)
      player.library.add(leader)
      99.times { player.library.add(Magic::Cards::Forest.new(game:, owner: player)) }
    end
    entry = record(players.first.commander.name, "Legendary Creature — Elf", %w[G B U])
    game.start!(deck_validator: described_class.new([entry, forest]), starting_player: players.first)
    expect(players.first.commander_colors).to contain_exactly(:green, :black, :blue)
    expect(players.first.library.count).to eq(92)
  end

  it "rejects an invalid deck before moving either player's commander" do
    game = Magic::Game.new(format: :commander)
    players = Array.new(2) { Magic::Player.new }
    game.add_players(*players)
    players.each do |player|
      player.add_commander(Magic::Cards::LathrilBladeOfTheElves.new(game:, owner: player))
    end
    expect { game.start!(deck_validator: validator) }.to raise_error(ArgumentError, /Unknown card/)
    expect(game.command_zone).to be_empty
    expect(game.current_turn).to be_nil
  end
end
