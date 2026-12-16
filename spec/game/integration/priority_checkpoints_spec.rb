# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Priority checkpoints (117.5, 603.3, 704.3)" do
  include_context "two player game"
  let(:game) { Magic::Game.new(enforce_priority: true) }
  before { go_to_main_phase! }

  def pass_around
    game.pass_priority!
    game.pass_priority!
  end

  it "waits for a suspended choice before checking toughness or granting priority" do
    bear = ResolvePermanent("Grizzly Bears")
    item = double(name: "Temporary shrink")
    allow(item).to receive(:resolve!) do
      bear.modify_toughness(-2)
      game.choices.add(Magic::Choice::RingBearer.new(player: p1))
    end
    game.stack.add(item)
    pass_around
    expect(game.priority_player).to be_nil
    expect(game.pass_priority!).to eq(:choice_pending)
    game.tick!
    expect(bear.zone).to be_battlefield
    game.resolve_choice!(target: bear)
    expect(bear.zone).to be_nil
    expect(game.priority_player).to eq(p1)
  end

  it "does not check for deaths between an automatic answer and the next instruction" do
    bear = ResolvePermanent("Grizzly Bears")
    item = double(name: "Temporary shrink")
    allow(item).to receive(:resolve!) do
      bear.modify_toughness(-2)
      game.add_choice(Magic::Choice::RingBearer.new(player: p1))
      game.tick!
      expect(bear.toughness).to eq(0)
      bear.modify_toughness(2)
    end
    game.stack.add(item)
    pass_around
    expect(bear.zone).to be_battlefield
    expect(bear.toughness).to eq(2)
  end

  it "asks for the entry type before stacking the separate look trigger" do
    ResolvePermanent("Gathering Stone", settle: false)
    game.tick!
    expect(game.stack).to be_empty
    expect(game.choices.first).to be_a(Magic::Choice::ChooseCreatureTypeForPermanent)
    game.resolve_choice!(creature_type: "Elf")
    expect(game.stack.first).to be_a(Magic::Cards::GatheringStone::ETB)
    expect(game.choices).to be_empty
    pass_around
    expect(game.choices.first).to be_a(Magic::Cards::GatheringStone::TopCardChoice)
  end

  it "announces an automatic trigger target before priority and rechecks after responses" do
    bear = ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Floodpits Drowner", settle: false)
    game.tick!
    expect(game.stack.first.targets).to eq([bear])
    expect(current_turn.events.grep(Magic::Events::BecameTarget).map(&:permanent)).to eq([bear])
    expect(bear).not_to be_tapped
    bear.grant_keyword(Magic::Keywords::HEXPROOF)
    game.tick!
    pass_around
    expect(bear).not_to be_tapped
    expect(game.stack).to be_empty
  end

  it "retains the controller of the trigger after its source changes control" do
    bear = ResolvePermanent("Grizzly Bears", owner: p2)
    source = ResolvePermanent("Floodpits Drowner", settle: false)
    game.tick!
    source.controller = p2
    expect(game.stack.first.controller).to eq(p1)
    pass_around
    expect(bear).to be_tapped
  end

  it "drops a required trigger without a legal target" do
    ResolvePermanent("Floodpits Drowner", settle: false)
    game.tick!
    expect(game.stack).to be_empty
    expect(game.choices).to be_empty
  end

  it "asks for a target before responses and preserves it through a save" do
    first = ResolvePermanent("Grizzly Bears", owner: p2)
    other = ResolvePermanent("Diregraf Ghoul", owner: p2)
    ResolvePermanent("Floodpits Drowner", settle: false)
    game.tick!
    expect(game.pass_priority!).to eq(:choice_pending)
    expect { game.resolve_choice!(target: p2) }.to raise_error(ArgumentError)
    game.resolve_choice!(target: first)
    expect(game.stack.first.targets).to eq([first])
    expect(first).not_to be_tapped
    restored = Marshal.load(Marshal.dump(game))
    expect(restored.stack.first.targets.first.name).to eq(first.name)
    first.destroy!
    pass_around
    expect(game.choices).to be_empty
    expect(game.battlefield.creatures).to include(other)
  end

  it "observes both deaths when zero toughness and lethal damage coincide" do
    first = ResolvePermanent("Poison Tip Archer")
    second = ResolvePermanent("Poison Tip Archer", owner: p2)
    first.modify_toughness(-3)
    second.take_damage(3)
    game.tick!
    expect(game.stack.map(&:actor)).to eq([second, first])
    2.times { pass_around }
    expect([p1.life, p2.life]).to eq([19, 19])
  end

  it "orders triggers from successive state-based checks in a single batch" do
    ResolvePermanent("Poison Tip Archer")
    lord = ResolvePermanent("Elvish Archdruid")
    elf = ResolvePermanent("Llanowar Elves")
    lord.take_damage(2)
    elf.take_damage(1)
    game.tick!
    expect(game.stack).to be_empty
    order = game.choices.first
    expect(order.choices.map { _1.event.permanent }).to contain_exactly(lord, elf)
    game.resolve_choice!(target: order.choices.last)
    expect(game.stack.first.event.permanent).to eq(lord)
  end

  it "uses the extra turn's active player and places triggers about triggering last" do
    game.take_additional_turn(player: p2)
    game.next_turn
    active = ResolvePermanent("Wolverine Riders", owner: p2)
    other = ResolvePermanent("Wolverine Riders", owner: p1)
    upkeep = Magic::Events::BeginningOfUpkeep.new(player: p2)
    doubled = Magic::Events::TriggerDoubled.new(source: active, permanent: active)
    late = Magic::TriggeredAbility.new(actor: active, event: doubled)
    game.queue_trigger!(late)
    other.receive_event(upkeep)
    active.receive_event(upkeep)
    game.tick!
    expect(game.stack.first).to eq(late)
    expect(game.stack.map(&:actor)).to eq([active, other, active])
  end

  it "keeps the legend choice open even if one legend also has lethal damage" do
    first = ResolvePermanent("Abomination of Llanowar")
    second = ResolvePermanent("Abomination of Llanowar", settle: false)
    first.take_damage(20)
    game.tick!
    expect(game.choices.first.choices).to contain_exactly(first, second)
    game.resolve_choice!(target: first)
    expect(p1.creatures).to be_empty
  end

  it "consumes failed draws even while a player can't lose" do
    p1.library.items.clear
    allow(p1).to receive(:can_lose?).and_return(false)
    p1.draw!
    game.tick!
    allow(p1).to receive(:can_lose?).and_call_original
    game.tick!
    expect(p1).not_to be_lost
    p1.draw!
    game.tick!
    expect(p1).to be_lost
  end

  it "detaches Equipment matching newly gained protection" do
    bear = ResolvePermanent("Grizzly Bears")
    bat = ResolvePermanent("Baseball Bat")
    expect(bat.attached_to).to eq(bear)
    bear.gains_protection_from_color(:green)
    game.tick!
    expect(bat.attached_to).to be_nil
    expect(bat.zone).to be_battlefield
    expect(bear.power).to eq(2)
  end
end
