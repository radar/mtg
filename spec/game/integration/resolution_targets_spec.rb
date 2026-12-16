# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Target legality at resolution (608.2b)" do
  include_context "two player game"
  before { go_to_main_phase! }

  it "removes a spell without countering it when its only target gains hexproof" do
    bolt = Card("Lightning Bolt")
    p1.add_mana(red: 1)
    p1.cast(card: bolt) { _1.pay_mana(red: 1).targeting(p2) }
    p2.gain_hexproof_until_end_of_turn!
    game.stack.resolve_top!

    expect(p2.life).to eq(20)
    expect(bolt.zone).to be_graveyard
    expect(current_turn.events.grep(Magic::Events::SpellCountered)).to be_empty
  end

  it "includes targets chosen through modes" do
    folly = Card("Seeker's Folly")
    p1.add_mana(black: 3)
    p1.cast(card: folly) do |action|
      action.pay_mana(black: 1, generic: { black: 2 })
      action.choose_mode(folly.modes.first) { _1.targeting(p2) }
    end
    p2.gain_hexproof_until_end_of_turn!
    game.stack.resolve_top!
    expect(game.stack).not_to be_pending_choices
    expect(folly.zone).to be_graveyard
  end

  it "rechecks an ability even when its source was sacrificed" do
    dart = ResolvePermanent("Silent Dart", owner: p1)
    bear = ResolvePermanent("Grizzly Bears", owner: p2)
    p1.add_mana(black: 4)
    p1.activate_ability(ability: dart.activated_abilities.first) do |action|
      action.targeting(bear).pay_mana(generic: { black: 4 }).pay(:self_sacrifice, dart)
    end
    bear.grant_keyword(Magic::Keywords::HEXPROOF)
    game.tick!
    expect(bear).to be_hexproof
    game.stack.resolve_top!
    expect(bear.damage).to eq(0)
    expect(game.battlefield.creatures).to include(bear)
  end

  it "preserves the second target's damage amount when the first becomes illegal" do
    p1.add_mana(red: 2)
    p1.cast(card: Card("Boulder Dash")) do |action|
      action.pay_mana(red: 1, generic: { red: 1 }).targeting(p2, p1)
    end
    p2.gain_hexproof_until_end_of_turn!
    game.stack.resolve_top!
    expect([p1.life, p2.life]).to eq([19, 20])
  end

  it "does not give a promised gift if every target has left" do
    mine = ResolvePermanent("Grizzly Bears", owner: p1)
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    p1.add_mana(green: 1)
    p1.cast(card: Card("Longstalk Brawl")) do |action|
      action.promise_gift
      action.pay_mana(green: 1).targeting(mine, theirs)
    end
    mine.destroy!
    theirs.destroy!
    game.stack.resolve_top!
    expect(p2.creatures).to be_empty
    expect(current_turn.events.grep(Magic::Events::GiftGiven)).to be_empty
  end

  it "exiles a flashback spell that loses its only target" do
    rite = Card("Rite Of The Moth")
    bear = Card("Grizzly Bears")
    [rite, bear].each { p1.graveyard.add(_1) }
    p1.add_mana(white: 2, black: 4)
    p1.cast_as(:flashback, card: rite) do |action|
      action.pay_mana(generic: { black: 3 }, white: 2, black: 1).targeting(bear)
    end
    bear.move_to_hand!
    game.stack.resolve_top!
    expect(rite.zone).to be_exile
    expect(bear.zone).to be_hand
  end

  it "rechecks a spell copy without moving the original card" do
    bolt = Card("Lightning Bolt")
    p1.hand.add(bolt)
    Magic::CopyEffect.put_copies_on_stack!(game, receiver: bolt, targets: [p2], controller: p1)
    p2.gain_hexproof_until_end_of_turn!
    game.stack.resolve_top!
    expect(p2.life).to eq(20)
    expect(bolt.zone).to be_hand
  end

  it "resolves the surviving mode when a different mode loses its target" do
    bear = ResolvePermanent("Grizzly Bears", owner: p1)
    command = Card("Brigids Command")
    p1.add_mana(green: 2, white: 1)
    p1.cast(card: command) do |action|
      action.pay_mana(green: 1, white: 1, generic: { green: 1 })
      action.choose_mode(command.class::CreateKithkin) { _1.targeting(p2) }
      action.choose_mode(command.class::Pump) { _1.targeting(bear) }
    end
    p2.gain_hexproof_until_end_of_turn!
    game.stack.resolve_top!
    expect(p2.creatures).to be_empty
    expect(bear.power).to eq(5)
  end

  it "rechecks restrictions relating the two targets" do
    mine = ResolvePermanent("Grizzly Bears", owner: p1)
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    p1.add_mana(blue: 2)
    p1.cast(card: Card("Run Away Together")) do |action|
      action.pay_mana(blue: 1, generic: { blue: 1 }).targeting(mine, theirs)
    end
    theirs.controller = p1
    game.stack.resolve_top!
    expect(game.battlefield.creatures).to contain_exactly(mine, theirs)
  end

  def cast_waltz(*targets)
    p1.add_mana(black: 2)
    p1.cast(card: Card("Macabre Waltz")) do |action|
      action.targeting(*targets).pay_mana(black: 1, generic: { black: 1 })
    end
  end

  it "ignores a card that left and returned but still resolves for the other card" do
    bear = Card("Grizzly Bears")
    ghoul = Card("Diregraf Ghoul")
    [bear, ghoul].each { p1.graveyard.add(_1) }
    cast_waltz(bear, ghoul)
    bear.move_to_hand!
    bear.move_to_graveyard!
    game.stack.resolve_top!
    expect(bear.zone).to be_graveyard
    expect(ghoul.zone).to be_hand
    expect(game.choices.first).to be_a(Magic::Choice::Discard)
  end

  it "still resolves with zero chosen targets" do
    cast_waltz
    game.stack.resolve_top!
    expect(game.choices.first).to be_a(Magic::Choice::Discard)
  end
end
