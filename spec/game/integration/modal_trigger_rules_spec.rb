# frozen_string_literal: true

require "spec_helper"

# 700.2b, 603.3d: a modal triggered ability's mode, and any target that mode needs, are chosen as it is put on the
# stack. Players respond to the ability knowing both.
RSpec.describe "Modal triggered abilities (700.2b)" do
  include_context "two player game"
  let(:game) { Magic::Game.new(enforce_priority: true) }

  before { go_to_main_phase! }

  def pass_round = game.players.size.times { game.pass_priority! }

  def cast_rhino
    card = Card("Proud Pack Rhino", owner: p1)
    p1.hand.add(card)
    p1.add_mana(white: 5)
    p1.cast(card:) { |a| a.auto_pay_mana }
    pass_round
  end

  it "asks for Proud Pack-Rhino's mode and target before the trigger is on the stack" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Grizzly Bears", owner: p1)
    cast_rhino
    expect(game.choices.first).to be_a(Magic::Choice::TriggerMode)
    expect(game.stack).to be_empty
    expect { game.resolve_choice!(mode: :sideways) }.to raise_error(ArgumentError)
    game.resolve_choice!(mode: :shield)
    expect(game.choices.first).to be_a(Magic::Choice::TriggerTarget)
    game.resolve_choice!(target: bears)
    expect(game.stack.map(&:class)).to eq([Magic::Cards::ProudPackRhino::EntersTrigger])
    expect(game.stack.first.targets).to eq([bears])
    pass_round
    expect(bears.counters.of_type(Magic::Counters::Shield).count).to eq(1)
  end

  it "keeps a pending mode decision through save and restore" do
    cast_rhino
    saved = Marshal.load(Marshal.dump(game))
    saved.resolve_choice!(mode: :proliferate)
    expect(saved.stack.map(&:class)).to eq([Magic::Cards::ProudPackRhino::EntersTrigger])
    expect(saved.stack.first.chosen_mode).to eq(:proliferate)
  end

  it "counts Gollum's mode as chosen once the trigger is stacked, even if it is countered" do
    gollum = ResolvePermanent("Gollum, Riddle Master", owner: p1)
    game.resolve_choice!(parity: :odd) if game.choices.any?
    game.pass_priority!
    bolt = Card("Lightning Bolt", owner: p2)
    p2.hand.add(bolt)
    p2.add_mana(red: 1)
    p2.cast(card: bolt) { _1.pay_mana(red: 1).targeting(p1) }
    expect(game.choices.first).to be_a(Magic::Choice::TriggerMode)
    game.resolve_choice!(mode: :draw)
    trigger = game.stack.select { _1.is_a?(Magic::Cards::GollumRiddleMaster::SpellCastTrigger) }.first
    expect(trigger.chosen_mode).to eq(:draw)
    game.stack.counter!(trigger)
    expect(gollum.card.chosen_modes).to eq([:draw])
  end

  it "puts a mode without targets straight on the stack" do
    cast_rhino
    game.resolve_choice!(mode: :proliferate)
    expect(game.choices).to be_empty
    expect(game.stack.map(&:class)).to eq([Magic::Cards::ProudPackRhino::EntersTrigger])
  end
end
