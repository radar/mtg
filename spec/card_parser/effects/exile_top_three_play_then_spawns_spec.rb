# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::ExileTopThreePlayThenSpawns do
  include_context "two player game"

  let(:text) do
    "Parsed Glimpse Spawns {2}{R}\nSorcery\n" \
      "Exile the top three cards of your library. You may play those cards this turn. At the beginning of the next end " \
      "step, if any of those cards remain exiled, put them into your graveyard, then create a 0/1 colorless Eldrazi " \
      "Spawn creature token for each card put into your graveyard this way. Those tokens have \"Sacrifice this token: " \
      "Add {C}.\"\n"
  end

  let!(:top) { [Card("Forest", owner: p1), Card("Grizzly Bears", owner: p1), Card("Island", owner: p1)] }

  before do
    unless Magic::Cards.const_defined?(:ParsedGlimpseSpawns)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    top.reverse_each { p1.library.add(_1) }
  end

  def cast
    card = Card("Parsed Glimpse Spawns", owner: p1)
    p1.hand.add(card)
    p1.add_mana(red: 3)
    p1.cast(card:) { |a| a.pay_mana(generic: { red: 2 }, red: 1) }
    game.stack.resolve!
    game.settle!
  end

  def spawns = p1.creatures.select { _1.name == "Eldrazi Spawn" }

  def end_step!
    current_turn.end!
    current_turn.cleanup!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the top three cards of your library" do
    cast

    expect(top.map(&:zone)).to all(be_exile)
  end

  it "lets you play those cards this turn only" do
    cast
    expect(game.play_permissions.permits?(top[1], p1)).to be(true)
    p1.play_land(land: top[0])
    expect(p1.lands.map(&:name)).to include("Forest")

    game.next_turn

    expect(game.play_permissions.permits?(top[1], p1)).to be(false)
  end

  it "puts unplayed cards into the graveyard at the end step and makes a Spawn for each" do
    cast
    p1.play_land(land: top[0])
    end_step!

    expect(top[1].zone).to be_graveyard
    expect(top[2].zone).to be_graveyard
    expect(spawns.size).to eq(2)
  end

  it "makes no tokens when no cards remain exiled" do
    cast
    top.each { _1.move_to_hand! }
    end_step!

    expect(spawns).to be_empty
  end
end
