require "spec_helper"

RSpec.describe "Trigger placement and resolution (603.3d, 608.2b)" do
  include_context "two player game"
  let(:game) { Magic::Game.new(enforce_priority: true) }

  before { go_to_main_phase! }

  it "announces both targets before priority and resolves on the survivor" do
    first = ResolvePermanent("Grizzly Bears")
    second = ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Byrke Long Ear Of The Law")
    expect { game.resolve_choice!(targets: [first, first]) }.to raise_error(ArgumentError)
    game.resolve_choice!(targets: [first, second])
    expect(current_turn.events.grep(Magic::Events::BecameTarget).map(&:permanent)).to eq([first, second])
    expect(second.power).to eq(2)
    first.destroy!
    2.times { game.pass_priority! }
    expect(second.power).to eq(3)
  end

  it "lets Swat redirect a trigger using the original controller's legal targets" do
    first = ResolvePermanent("Grizzly Bears")
    second = ResolvePermanent("Grizzly Bears")
    other = ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Byrke Long Ear Of The Law")
    game.resolve_choice!(targets: [first, second])
    trigger = game.stack.first
    Card("Deflecting Swat", owner: p2).resolve!(target: trigger)
    game.resolve_choice!
    expect(game.choices.first.chooser).to equal(p2)
    expect { game.resolve_choice!(targets: [second, second]) }.to raise_error(ArgumentError)
    game.resolve_choice!(targets: [second, other])
    2.times { game.pass_priority! }
    expect([first.power, second.power, other.power]).to eq([2, 3, 3])
  end

  it "uses the creator of a delayed trigger after its source changes control" do
    source = ResolvePermanent("Grizzly Bears")
    victim = ResolvePermanent("Grizzly Bears")
    game.add_delayed_trigger(source: source, event_class: Magic::Events::CreatureDied,
      trigger_class: Magic::Cards::WaltzOfRage::CreatureDiedTrigger)
    source.controller = p2
    top = p1.library.first
    victim.destroy!
    game.tick!
    2.times { game.pass_priority! }
    expect(top.zone).to equal(game.exile)
  end

  it "does not gain life if the only chosen graveyard target leaves and returns" do
    card = Card("Forest")
    p1.graveyard.add(card)
    ResolvePermanent("Rooftop Percher")
    game.resolve_choice!(targets: [card])
    card.move_to_hand!
    card.move_to_graveyard!
    2.times { game.pass_priority! }
    expect(card.zone).to equal(p1.graveyard)
    expect(p1.life).to eq(20)
  end

  it "exiles every card present when Bojuka Bog resolves" do
    ResolvePermanent("Bojuka Bog")
    game.resolve_choice!(target: p2)
    cards = 4.times.map { Card("Forest", owner: p2) }
    cards.each { p2.graveyard.add(_1) }
    2.times { game.pass_priority! }
    expect(game.exile.to_a).to match_array(cards)
  end
end
