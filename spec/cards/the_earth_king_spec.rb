# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Cards::TheEarthKing do
  include_context "two player game"

  let!(:earth_king) { ResolvePermanent("The Earth King", owner: p1) }
  let(:forests) { Array.new(3) { Card("Forest", owner: p1) } }

  def bears = p1.creatures.select { _1.name == "Bear" }

  def attack_with(*attackers)
    skip_to_combat!
    current_turn.declare_attackers!
    attackers.each { p1.declare_attacker(attacker: _1, target: p2) }
    current_turn.attackers_declared!
    game.tick!
  end

  before { forests.each { p1.library.add(_1) } }

  it "is a 2/2 legendary Human Noble Ally" do
    expect(earth_king.card).to be_legendary
    expect([earth_king.power, earth_king.toughness]).to eq([2, 2])
  end

  it "creates a 4/4 green Bear token when it enters" do
    expect(bears.size).to eq(1)
    bear = bears.first
    expect([bear.power, bear.toughness]).to eq([4, 4])
    expect(bear.colors).to eq([:green])
  end

  it "searches for up to that many basic lands when creatures with power 4 or greater attack" do
    dreadmaws = Array.new(2) { ResolvePermanent("Colossal Dreadmaw", owner: p1) }
    attack_with(*dreadmaws, earth_king)

    choice = game.choices.last
    expect(choice).to be_a(Magic::Cards::TheEarthKing::LandSearch)
    expect(choice.upto).to eq(2)
    game.resolve_choice!(targets: forests.first(2))

    lands = p1.lands.select { forests.include?(_1.card) }
    expect(lands.size).to eq(2)
    expect(lands).to all(be_tapped)
  end

  context "when an attacker's power drops before the ability resolves" do
    let(:dreadmaws) { Array.new(2) { ResolvePermanent("Colossal Dreadmaw", owner: p1) } }

    # Declaring attackers settles at once, so build the ability from the real event and resolve it by hand, with
    # the power drop in between.
    let(:trigger) do
      attack_with(*dreadmaws)
      game.choices.clear
      event = current_turn.events.find { _1.is_a?(Magic::Events::FinalAttackersDeclared) }
      described_class::BigAttackersTrigger.new(event:, actor: earth_king)
    end

    before do
      expect(trigger.trigger!).to be(true)
      dreadmaws.first.modify_power(-4, until_eot: true)
      game.tick!
    end

    it "still searches for the number of attackers that triggered it" do
      expect(dreadmaws.first.power).to eq(2)
      trigger.call
      expect(game.choices.last.upto).to eq(2)
    end

    it "gives a copy of the ability the same count" do
      trigger.copy_and_call!
      expect(game.choices.last.upto).to eq(2)
    end
  end

  it "does not trigger when only small creatures attack" do
    attack_with(earth_king)

    expect(game.choices).to be_empty
  end

  it "does not trigger for an opponent's big attackers" do
    ResolvePermanent("Colossal Dreadmaw", owner: p2)
    game.next_turn
    skip_to_combat!
    current_turn.declare_attackers!
    p2.declare_attacker(attacker: p2.creatures.first, target: p1)
    current_turn.attackers_declared!
    game.tick!

    expect(game.choices).to be_empty
  end
end
